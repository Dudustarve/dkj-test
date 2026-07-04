// =============================================================================
// Module: riscv_core (rtl_v01)
//
// Adapter top-level that wraps src_replace's riscv_cpu + two cache_sram_bridge
// instances, presenting the same interface as the original riscv_core (rtl_v00)
// so that CHIP_TOP and the testbench remain unchanged.
//
// Architecture:
//   riscv_core
//    ├── u_riscv_cpu   (riscv_cpu: CPU pipeline + icache + dcache)
//    ├── u_wrap_iram   (cache_sram_bridge: icache <-> SRAM macro for IRAM)
//    └── u_wrap_dram   (cache_sram_bridge: dcache <-> SRAM macro for DRAM)
//
// Key design decisions:
//   - Bridge instance names are u_wrap_iram / u_wrap_dram to preserve the
//     hierarchical path used by environment.sv for SRAM initialization:
//       `TB.U_CHIP_TOP.u_riscv_core.u_wrap_iram.u_ram_8192_32.mem_array[i]
//   - Reset polarity conversion: sys_rst_n (active-low) -> rst (active-high)
//   - led_test driven by PC via hierarchical reference (simulation-safe)
//   - No extra command staging registers; cache_sram_bridge provides
//     combinational pass-through to SRAM with zero-bubble back-to-back support
// =============================================================================

`include "defines.v"

module riscv_core (
    // Same interface as original rtl_v00 riscv_core
    input           sys_clk     ,
    input           sys_rst_n   ,
    input           mtip_i      ,
    input  [`PLIC_NUM_SRC-1:0] ext_irq_i,
    input           uart_rx_i,
    output          uart_tx_o,
    output  reg     led_test
);

// =============================================================================
// Reset polarity conversion
// Original project: sys_rst_n (active-low)
// src_replace CPU:  rst        (active-high)
// =============================================================================
wire rst = ~sys_rst_n;

// =============================================================================
// LED test logic (replicate original behavior)
// Original: toggle led_test when fetch word PC == 32'h1000.
// After RV32C front-end alignment, reg_pc0.pc_o is fetch word PC rather than
// architectural instruction PC. This LED path is only a coarse simulation hook.
// =============================================================================
wire [31:0] fetch_word_pc_monitor = u_riscv_cpu.reg_pc0.pc_o;

always @(posedge sys_clk or negedge sys_rst_n) begin
    if (!sys_rst_n)
        led_test <= 1'b1;
    else if (fetch_word_pc_monitor == 32'h1000)
        led_test <= ~led_test;
end

// =============================================================================
// Internal wires: icache mem-side <-> AXI-Lite bridge / IRAM slave
// =============================================================================
wire [1:0]  imem_rw_flag;
wire [31:0] imem_addr;
wire [31:0] imem_read_data;
wire [31:0] imem_write_data;
wire [3:0]  imem_write_mask;
wire        imem_busy;
wire        imem_done;

// =============================================================================
// Internal wires: dcache mem-side <-> AXI-Lite bridge / DRAM slave
// =============================================================================
wire [1:0]  dmem_rw_flag;
wire [31:0] dmem_addr;
wire [31:0] dmem_read_data;
wire [31:0] dmem_write_data;
wire [3:0]  dmem_write_mask;
wire        dmem_busy;
wire        dmem_done;

// =============================================================================
// Local uncached MMIO channel: riscv_cpu <-> local router <-> CLINT/PLIC
// =============================================================================
wire        cpu_local_re;
wire        cpu_local_we;
wire [31:0] cpu_local_addr;
wire [3:0]  cpu_local_wstrb;
wire [31:0] cpu_local_wdata;
wire [31:0] cpu_local_rdata;
wire        cpu_local_busy;
wire        cpu_local_done;
wire        cpu_local_error;

// External uncached MMIO channel from riscv_cpu (to AXI-Lite M2).
wire        cpu_mmio_re;
wire        cpu_mmio_we;
wire [31:0] cpu_mmio_addr;
wire [3:0]  cpu_mmio_wstrb;
wire [31:0] cpu_mmio_wdata;
wire [31:0] cpu_mmio_rdata;
wire        cpu_mmio_busy;
wire        cpu_mmio_done;
wire        cpu_mmio_error;

wire        clint_msip;
wire        clint_mtip;
wire        plic_meip;
wire        timer_irq;
wire        uart_irq;
wire [`PLIC_NUM_SRC-1:0] ext_irq_mux;

wire local_hit_clint = (cpu_local_addr >= `CLINT_BASE) &&
                       (cpu_local_addr < (`CLINT_BASE + `CLINT_SIZE));
wire local_hit_plic  = (cpu_local_addr >= `PLIC_BASE) &&
                       (cpu_local_addr < (`PLIC_BASE + `PLIC_SIZE));

wire clint_req_re = cpu_local_re && local_hit_clint;
wire clint_req_we = cpu_local_we && local_hit_clint;
wire plic_req_re = cpu_local_re && local_hit_plic;
wire plic_req_we = cpu_local_we && local_hit_plic;

wire [31:0] clint_rsp_rdata;
wire clint_rsp_busy;
wire clint_rsp_done;
wire clint_rsp_error;

wire [31:0] plic_rsp_rdata;
wire plic_rsp_busy;
wire plic_rsp_done;
wire plic_rsp_error;

reg miss_pending_r;

always @(posedge sys_clk or posedge rst) begin
    if (rst) begin
        miss_pending_r <= 1'b0;
    end else if (miss_pending_r) begin
        miss_pending_r <= 1'b0;
    end else if ((cpu_local_re || cpu_local_we) && !local_hit_clint && !local_hit_plic) begin
        miss_pending_r <= 1'b1;
    end
end

assign cpu_local_rdata = local_hit_clint ? clint_rsp_rdata :
                         (local_hit_plic ? plic_rsp_rdata : 32'b0);
assign cpu_local_busy = clint_rsp_busy || plic_rsp_busy || miss_pending_r;
assign cpu_local_done = clint_rsp_done || plic_rsp_done || miss_pending_r;
assign cpu_local_error = (clint_rsp_done && clint_rsp_error) ||
                         (plic_rsp_done && plic_rsp_error) ||
                         miss_pending_r;

// (`PLIC_NUM_SRC-1) : 0 外部中断，其中低2位复用 1 UART中断，0 定时器中断
assign ext_irq_mux = ext_irq_i | {{(`PLIC_NUM_SRC-2){1'b0}}, uart_irq, timer_irq};

// =============================================================================
// riscv_cpu instance (CPU pipeline + icache + dcache)
//
// riscv_cpu packs two memory channels into flat buses:
//   mem_data_i[63:32] = icache mem read data  |  mem_data_i[31:0] = dcache
//   mem_rwe_o [3:2]   = icache mem rw flag    |  mem_rwe_o [1:0]  = dcache
//   mem_addr_o[63:32] = icache mem addr       |  mem_addr_o[31:0] = dcache
//   mem_sel_o [7:4]   = icache mem write mask  |  mem_sel_o [3:0]  = dcache
//   mem_data_o[63:32] = icache mem write data  |  mem_data_o[31:0] = dcache
//   mem_busy_i[1]     = icache mem busy        |  mem_busy_i[0]    = dcache
//   mem_done_i[1]     = icache mem done        |  mem_done_i[0]    = dcache
// =============================================================================
riscv_cpu u_riscv_cpu (
    .clk        ( sys_clk                              ),
    .rst        ( rst                                  ),
    .msip_i     ( clint_msip                           ),
    // Compatibility hook: external mtip_i may be injected in legacy tests.
    .mtip_i     ( clint_mtip | mtip_i                  ),
    .meip_i     ( plic_meip                            ),
    .local_re_o ( cpu_local_re                         ),
    .local_we_o ( cpu_local_we                         ),
    .local_addr_o( cpu_local_addr                      ),
    .local_wstrb_o( cpu_local_wstrb                    ),
    .local_wdata_o( cpu_local_wdata                    ),
    .local_rdata_i( cpu_local_rdata                    ),
    .local_busy_i ( cpu_local_busy                     ),
    .local_done_i ( cpu_local_done                     ),
    .local_error_i( cpu_local_error                    ),
    .mmio_re_o   ( cpu_mmio_re                          ),
    .mmio_we_o   ( cpu_mmio_we                          ),
    .mmio_addr_o ( cpu_mmio_addr                        ),
    .mmio_wstrb_o( cpu_mmio_wstrb                       ),
    .mmio_wdata_o( cpu_mmio_wdata                       ),
    .mmio_rdata_i( cpu_mmio_rdata                       ),
    .mmio_busy_i ( cpu_mmio_busy                        ),
    .mmio_done_i ( cpu_mmio_done                        ),
    .mmio_error_i( cpu_mmio_error                       ),
    // Memory read data:  {icache_channel, dcache_channel}
    .mem_data_i ( {imem_read_data,  dmem_read_data}    ),
    // Memory busy:       {icache, dcache}
    .mem_busy_i ( {imem_busy,       dmem_busy}         ),
    // Memory done:       {icache, dcache}
    .mem_done_i ( {imem_done,       dmem_done}         ),
    // Memory rw flag:    {icache[1:0], dcache[1:0]}
    .mem_rwe_o  ( {imem_rw_flag,    dmem_rw_flag}      ),
    // Memory address:    {icache, dcache}
    .mem_addr_o ( {imem_addr,       dmem_addr}         ),
    // Memory write mask: {icache[3:0], dcache[3:0]}
    .mem_sel_o  ( {imem_write_mask, dmem_write_mask}   ),
    // Memory write data: {icache, dcache}
    .mem_data_o ( {imem_write_data, dmem_write_data}   )
);

clint_local u_clint_local (
    .clk        (sys_clk),
    .rst        (rst),
    .req_re_i   (clint_req_re),
    .req_we_i   (clint_req_we),
    .req_addr_i (cpu_local_addr),
    .req_wdata_i(cpu_local_wdata),
    .req_wstrb_i(cpu_local_wstrb),
    .rsp_rdata_o(clint_rsp_rdata),
    .rsp_busy_o (clint_rsp_busy),
    .rsp_done_o (clint_rsp_done),
    .rsp_error_o(clint_rsp_error),
    .msip_o     (clint_msip),
    .mtip_o     (clint_mtip)
);

plic_local #(
    .NUM_SRC(`PLIC_NUM_SRC),
    .PRIO_WIDTH(`PLIC_PRIO_WIDTH)
) u_plic_local (
    .clk        (sys_clk),
    .rst        (rst),
    .ext_irq_i  (ext_irq_mux),
    .req_re_i   (plic_req_re),
    .req_we_i   (plic_req_we),
    .req_addr_i (cpu_local_addr),
    .req_wdata_i(cpu_local_wdata),
    .req_wstrb_i(cpu_local_wstrb),
    .rsp_rdata_o(plic_rsp_rdata),
    .rsp_busy_o (plic_rsp_busy),
    .rsp_done_o (plic_rsp_done),
    .rsp_error_o(plic_rsp_error),
    .meip_o     (plic_meip)
);

// =============================================================================
// AXI-Lite bridges + SRAM-backed slaves for icache/dcache
//   Two cache-side AXI masters are routed through AXI_Lite_Bridge_2x5.
//   Instance names u_wrap_iram/u_wrap_dram are preserved so that the
//   testbench hierarchical paths for SRAM initialization remain valid:
//     `TB.U_CHIP_TOP.u_riscv_core.u_wrap_iram.u_ram_8192_32.mem_array[i]
//     `TB.U_CHIP_TOP.u_riscv_core.u_wrap_dram.u_ram_8192_32.mem_array[i]
// =============================================================================

// AXI-Lite master side (icache)
wire [31:0] imem_axi_awaddr;
wire        imem_axi_awvalid;
wire        imem_axi_awready;
wire [31:0] imem_axi_wdata;
wire [3:0]  imem_axi_wstrb;
wire        imem_axi_wvalid;
wire        imem_axi_wready;
wire [1:0]  imem_axi_bresp;
wire        imem_axi_bvalid;
wire        imem_axi_bready;
wire [31:0] imem_axi_araddr;
wire        imem_axi_arvalid;
wire        imem_axi_arready;
wire [31:0] imem_axi_rdata;
wire [1:0]  imem_axi_rresp;
wire        imem_axi_rvalid;
wire        imem_axi_rready;

// AXI-Lite master side (dcache)
wire [31:0] dmem_axi_awaddr;
wire        dmem_axi_awvalid;
wire        dmem_axi_awready;
wire [31:0] dmem_axi_wdata;
wire [3:0]  dmem_axi_wstrb;
wire        dmem_axi_wvalid;
wire        dmem_axi_wready;
wire [1:0]  dmem_axi_bresp;
wire        dmem_axi_bvalid;
wire        dmem_axi_bready;
wire [31:0] dmem_axi_araddr;
wire        dmem_axi_arvalid;
wire        dmem_axi_arready;
wire [31:0] dmem_axi_rdata;
wire [1:0]  dmem_axi_rresp;
wire        dmem_axi_rvalid;
wire        dmem_axi_rready;

// AXI-Lite master side (mmio)
wire [31:0] mmio_axi_awaddr;
wire        mmio_axi_awvalid;
wire        mmio_axi_awready;
wire [31:0] mmio_axi_wdata;
wire [3:0]  mmio_axi_wstrb;
wire        mmio_axi_wvalid;
wire        mmio_axi_wready;
wire [1:0]  mmio_axi_bresp;
wire        mmio_axi_bvalid;
wire        mmio_axi_bready;
wire [31:0] mmio_axi_araddr;
wire        mmio_axi_arvalid;
wire        mmio_axi_arready;
wire [31:0] mmio_axi_rdata;
wire [1:0]  mmio_axi_rresp;
wire        mmio_axi_rvalid;
wire        mmio_axi_rready;

// AXI-Lite slave side (5 targets)
wire [31:0] s0_axi_awaddr;
wire        s0_axi_awvalid;
wire        s0_axi_awready;
wire [31:0] s0_axi_wdata;
wire [3:0]  s0_axi_wstrb;
wire        s0_axi_wvalid;
wire        s0_axi_wready;
wire [1:0]  s0_axi_bresp;
wire        s0_axi_bvalid;
wire        s0_axi_bready;
wire [31:0] s0_axi_araddr;
wire        s0_axi_arvalid;
wire        s0_axi_arready;
wire [31:0] s0_axi_rdata;
wire [1:0]  s0_axi_rresp;
wire        s0_axi_rvalid;
wire        s0_axi_rready;

wire [31:0] s1_axi_awaddr;
wire        s1_axi_awvalid;
wire        s1_axi_awready;
wire [31:0] s1_axi_wdata;
wire [3:0]  s1_axi_wstrb;
wire        s1_axi_wvalid;
wire        s1_axi_wready;
wire [1:0]  s1_axi_bresp;
wire        s1_axi_bvalid;
wire        s1_axi_bready;
wire [31:0] s1_axi_araddr;
wire        s1_axi_arvalid;
wire        s1_axi_arready;
wire [31:0] s1_axi_rdata;
wire [1:0]  s1_axi_rresp;
wire        s1_axi_rvalid;
wire        s1_axi_rready;

wire [31:0] s2_axi_awaddr;
wire        s2_axi_awvalid;
wire        s2_axi_awready;
wire [31:0] s2_axi_wdata;
wire [3:0]  s2_axi_wstrb;
wire        s2_axi_wvalid;
wire        s2_axi_wready;
wire [1:0]  s2_axi_bresp;
wire        s2_axi_bvalid;
wire        s2_axi_bready;
wire [31:0] s2_axi_araddr;
wire        s2_axi_arvalid;
wire        s2_axi_arready;
wire [31:0] s2_axi_rdata;
wire [1:0]  s2_axi_rresp;
wire        s2_axi_rvalid;
wire        s2_axi_rready;

wire [31:0] s3_axi_awaddr;
wire        s3_axi_awvalid;
wire        s3_axi_awready;
wire [31:0] s3_axi_wdata;
wire [3:0]  s3_axi_wstrb;
wire        s3_axi_wvalid;
wire        s3_axi_wready;
wire [1:0]  s3_axi_bresp;
wire        s3_axi_bvalid;
wire        s3_axi_bready;
wire [31:0] s3_axi_araddr;
wire        s3_axi_arvalid;
wire        s3_axi_arready;
wire [31:0] s3_axi_rdata;
wire [1:0]  s3_axi_rresp;
wire        s3_axi_rvalid;
wire        s3_axi_rready;

wire [31:0] s4_axi_awaddr;
wire        s4_axi_awvalid;
wire        s4_axi_wvalid;
wire [31:0] s4_axi_wdata;
wire [3:0]  s4_axi_wstrb;
wire        s4_axi_bready;
wire [31:0] s4_axi_araddr;
wire        s4_axi_arvalid;
wire        s4_axi_rready;

wire        s4_axi_awready = 1'b1;
wire        s4_axi_wready  = 1'b1;
wire [1:0]  s4_axi_bresp   = 2'b00; // 正常
wire        s4_axi_bvalid  = 1'b1;
wire        s4_axi_arready = 1'b1;
wire [31:0] s4_axi_rdata   = 32'd0;
wire [1:0]  s4_axi_rresp   = 2'b00;
wire        s4_axi_rvalid  = 1'b1;

// ------------------------ Instruction RAM path ------------------------
// riscv_cpu icache mem-side -> cache_mem_to_axil_master_bridge_v3
//   -> axi_lite_sram_slave_wrapper (u_wrap_iram)

cache_mem_to_axil_master_bridge_v3 u_imem_axil_bridge (
    .clk            ( sys_clk           ),
    .rst            ( rst               ),
    // cache-side interface
    .mem_rw_flag    ( imem_rw_flag      ),
    .mem_addr       ( imem_addr         ),
    .mem_read_data  ( imem_read_data    ),
    .mem_write_data ( imem_write_data   ),
    .mem_write_mask ( imem_write_mask   ),
    .mem_busy       ( imem_busy         ),
    .mem_done       ( imem_done         ),
    // Access-fault is intentionally not derived from sticky bridge error.
    // Current minimal trap scope uses only misaligned and SYSTEM-related traps.
    .resp_error     ( /* unused */      ),
    // AXI4-Lite master interface
    .M_AXI_AWADDR   ( imem_axi_awaddr   ),
    .M_AXI_AWVALID  ( imem_axi_awvalid  ),
    .M_AXI_AWREADY  ( imem_axi_awready  ),
    .M_AXI_WDATA    ( imem_axi_wdata    ),
    .M_AXI_WSTRB    ( imem_axi_wstrb    ),
    .M_AXI_WVALID   ( imem_axi_wvalid   ),
    .M_AXI_WREADY   ( imem_axi_wready   ),
    .M_AXI_BRESP    ( imem_axi_bresp    ),
    .M_AXI_BVALID   ( imem_axi_bvalid   ),
    .M_AXI_BREADY   ( imem_axi_bready   ),
    .M_AXI_ARADDR   ( imem_axi_araddr   ),
    .M_AXI_ARVALID  ( imem_axi_arvalid  ),
    .M_AXI_ARREADY  ( imem_axi_arready  ),
    .M_AXI_RDATA    ( imem_axi_rdata    ),
    .M_AXI_RRESP    ( imem_axi_rresp    ),
    .M_AXI_RVALID   ( imem_axi_rvalid   ),
    .M_AXI_RREADY   ( imem_axi_rready   )
);

axi_lite_sram_slave_wrapper #(
    .DATA_WIDTH (32),
    .ADDR_WIDTH (32),
    .MEM_WORDS  (8192),
    .INIT_FILE  ("")
) u_wrap_iram (
    .clk            ( sys_clk           ),
    .rst            ( rst               ),
    // AXI4-Lite slave interface
    .S_AXI_AWADDR   ( s0_axi_awaddr     ),
    .S_AXI_AWVALID  ( s0_axi_awvalid    ),
    .S_AXI_AWREADY  ( s0_axi_awready    ),
    .S_AXI_WDATA    ( s0_axi_wdata      ),
    .S_AXI_WSTRB    ( s0_axi_wstrb      ),
    .S_AXI_WVALID   ( s0_axi_wvalid     ),
    .S_AXI_WREADY   ( s0_axi_wready     ),
    .S_AXI_BRESP    ( s0_axi_bresp      ),
    .S_AXI_BVALID   ( s0_axi_bvalid     ),
    .S_AXI_BREADY   ( s0_axi_bready     ),
    .S_AXI_ARADDR   ( s0_axi_araddr     ),
    .S_AXI_ARVALID  ( s0_axi_arvalid    ),
    .S_AXI_ARREADY  ( s0_axi_arready    ),
    .S_AXI_RDATA    ( s0_axi_rdata      ),
    .S_AXI_RRESP    ( s0_axi_rresp      ),
    .S_AXI_RVALID   ( s0_axi_rvalid     ),
    .S_AXI_RREADY   ( s0_axi_rready     )
);

// -------------------------- Data RAM path ----------------------------
// riscv_cpu dcache mem-side -> cache_mem_to_axil_master_bridge_v3
//   -> axi_lite_sram_slave_wrapper (u_wrap_dram)

cache_mem_to_axil_master_bridge_v3 u_dmem_axil_bridge (
    .clk            ( sys_clk           ),
    .rst            ( rst               ),
    // cache-side interface
    .mem_rw_flag    ( dmem_rw_flag      ),
    //.mem_addr       ( {16'b0, 1'b1, dmem_addr[14:0]}         ),
    .mem_addr       ( dmem_addr         ),
    .mem_read_data  ( dmem_read_data    ),
    .mem_write_data ( dmem_write_data   ),
    .mem_write_mask ( dmem_write_mask   ),
    .mem_busy       ( dmem_busy         ),
    .mem_done       ( dmem_done         ),
    // Same rationale as instruction bridge: sticky error is not a precise
    // per-transaction fault marker for architectural exception commit.
    .resp_error     ( /* unused */      ),
    // AXI4-Lite master interface
    .M_AXI_AWADDR   ( dmem_axi_awaddr   ),
    .M_AXI_AWVALID  ( dmem_axi_awvalid  ),
    .M_AXI_AWREADY  ( dmem_axi_awready  ),
    .M_AXI_WDATA    ( dmem_axi_wdata    ),
    .M_AXI_WSTRB    ( dmem_axi_wstrb    ),
    .M_AXI_WVALID   ( dmem_axi_wvalid   ),
    .M_AXI_WREADY   ( dmem_axi_wready   ),
    .M_AXI_BRESP    ( dmem_axi_bresp    ),
    .M_AXI_BVALID   ( dmem_axi_bvalid   ),
    .M_AXI_BREADY   ( dmem_axi_bready   ),
    .M_AXI_ARADDR   ( dmem_axi_araddr   ),
    .M_AXI_ARVALID  ( dmem_axi_arvalid  ),
    .M_AXI_ARREADY  ( dmem_axi_arready  ),
    .M_AXI_RDATA    ( dmem_axi_rdata    ),
    .M_AXI_RRESP    ( dmem_axi_rresp    ),
    .M_AXI_RVALID   ( dmem_axi_rvalid   ),
    .M_AXI_RREADY   ( dmem_axi_rready   )
);

// -------------------------- MMIO path -------------------------------
// riscv_cpu mmio channel -> cache_mem_to_axil_master_bridge_v3

cache_mem_to_axil_master_bridge_v3 u_mmio_axil_bridge (
    .clk            ( sys_clk           ),
    .rst            ( rst               ),
    // mmio-side interface
    .mem_rw_flag    ( {cpu_mmio_we, cpu_mmio_re} ),
    .mem_addr       ( cpu_mmio_addr     ),
    .mem_read_data  ( cpu_mmio_rdata    ),
    .mem_write_data ( cpu_mmio_wdata    ),
    .mem_write_mask ( cpu_mmio_wstrb    ),
    .mem_busy       ( cpu_mmio_busy     ),
    .mem_done       ( cpu_mmio_done     ),
    .resp_error     ( cpu_mmio_error    ),
    // AXI4-Lite master interface
    .M_AXI_AWADDR   ( mmio_axi_awaddr   ),
    .M_AXI_AWVALID  ( mmio_axi_awvalid  ),
    .M_AXI_AWREADY  ( mmio_axi_awready  ),
    .M_AXI_WDATA    ( mmio_axi_wdata    ),
    .M_AXI_WSTRB    ( mmio_axi_wstrb    ),
    .M_AXI_WVALID   ( mmio_axi_wvalid   ),
    .M_AXI_WREADY   ( mmio_axi_wready   ),
    .M_AXI_BRESP    ( mmio_axi_bresp    ),
    .M_AXI_BVALID   ( mmio_axi_bvalid   ),
    .M_AXI_BREADY   ( mmio_axi_bready   ),
    .M_AXI_ARADDR   ( mmio_axi_araddr   ),
    .M_AXI_ARVALID  ( mmio_axi_arvalid  ),
    .M_AXI_ARREADY  ( mmio_axi_arready  ),
    .M_AXI_RDATA    ( mmio_axi_rdata    ),
    .M_AXI_RRESP    ( mmio_axi_rresp    ),
    .M_AXI_RVALID   ( mmio_axi_rvalid   ),
    .M_AXI_RREADY   ( mmio_axi_rready   )
);

AXI_Lite_Bridge_3x5 u_soc_axil_bridge (
    .clk            ( sys_clk         ),
    .rst_n          ( sys_rst_n       ),

    .M0_AXI_AWADDR  ( imem_axi_awaddr ),
    .M0_AXI_AWVALID ( imem_axi_awvalid),
    .M0_AXI_AWREADY ( imem_axi_awready),
    .M0_AXI_WDATA   ( imem_axi_wdata  ),
    .M0_AXI_WSTRB   ( imem_axi_wstrb  ),
    .M0_AXI_WVALID  ( imem_axi_wvalid ),
    .M0_AXI_WREADY  ( imem_axi_wready ),
    .M0_AXI_BRESP   ( imem_axi_bresp  ),
    .M0_AXI_BVALID  ( imem_axi_bvalid ),
    .M0_AXI_BREADY  ( imem_axi_bready ),
    .M0_AXI_ARADDR  ( imem_axi_araddr ),
    .M0_AXI_ARVALID ( imem_axi_arvalid),
    .M0_AXI_ARREADY ( imem_axi_arready),
    .M0_AXI_RDATA   ( imem_axi_rdata  ),
    .M0_AXI_RRESP   ( imem_axi_rresp  ),
    .M0_AXI_RVALID  ( imem_axi_rvalid ),
    .M0_AXI_RREADY  ( imem_axi_rready ),

    .M1_AXI_AWADDR  ( dmem_axi_awaddr ),
    .M1_AXI_AWVALID ( dmem_axi_awvalid),
    .M1_AXI_AWREADY ( dmem_axi_awready),
    .M1_AXI_WDATA   ( dmem_axi_wdata  ),
    .M1_AXI_WSTRB   ( dmem_axi_wstrb  ),
    .M1_AXI_WVALID  ( dmem_axi_wvalid ),
    .M1_AXI_WREADY  ( dmem_axi_wready ),
    .M1_AXI_BRESP   ( dmem_axi_bresp  ),
    .M1_AXI_BVALID  ( dmem_axi_bvalid ),
    .M1_AXI_BREADY  ( dmem_axi_bready ),
    .M1_AXI_ARADDR  ( dmem_axi_araddr ),
    .M1_AXI_ARVALID ( dmem_axi_arvalid),
    .M1_AXI_ARREADY ( dmem_axi_arready),
    .M1_AXI_RDATA   ( dmem_axi_rdata  ),
    .M1_AXI_RRESP   ( dmem_axi_rresp  ),
    .M1_AXI_RVALID  ( dmem_axi_rvalid ),
    .M1_AXI_RREADY  ( dmem_axi_rready ),

    .M2_AXI_AWADDR  ( mmio_axi_awaddr ),
    .M2_AXI_AWVALID ( mmio_axi_awvalid),
    .M2_AXI_AWREADY ( mmio_axi_awready),
    .M2_AXI_WDATA   ( mmio_axi_wdata  ),
    .M2_AXI_WSTRB   ( mmio_axi_wstrb  ),
    .M2_AXI_WVALID  ( mmio_axi_wvalid ),
    .M2_AXI_WREADY  ( mmio_axi_wready ),
    .M2_AXI_BRESP   ( mmio_axi_bresp  ),
    .M2_AXI_BVALID  ( mmio_axi_bvalid ),
    .M2_AXI_BREADY  ( mmio_axi_bready ),
    .M2_AXI_ARADDR  ( mmio_axi_araddr ),
    .M2_AXI_ARVALID ( mmio_axi_arvalid),
    .M2_AXI_ARREADY ( mmio_axi_arready),
    .M2_AXI_RDATA   ( mmio_axi_rdata  ),
    .M2_AXI_RRESP   ( mmio_axi_rresp  ),
    .M2_AXI_RVALID  ( mmio_axi_rvalid ),
    .M2_AXI_RREADY  ( mmio_axi_rready ),

    .S0_AXI_AWADDR  ( s0_axi_awaddr   ),
    .S0_AXI_AWVALID ( s0_axi_awvalid  ),
    .S0_AXI_AWREADY ( s0_axi_awready  ),
    .S0_AXI_WDATA   ( s0_axi_wdata    ),
    .S0_AXI_WSTRB   ( s0_axi_wstrb    ),
    .S0_AXI_WVALID  ( s0_axi_wvalid   ),
    .S0_AXI_WREADY  ( s0_axi_wready   ),
    .S0_AXI_BRESP   ( s0_axi_bresp    ),
    .S0_AXI_BVALID  ( s0_axi_bvalid   ),
    .S0_AXI_BREADY  ( s0_axi_bready   ),
    .S0_AXI_ARADDR  ( s0_axi_araddr   ),
    .S0_AXI_ARVALID ( s0_axi_arvalid  ),
    .S0_AXI_ARREADY ( s0_axi_arready  ),
    .S0_AXI_RDATA   ( s0_axi_rdata    ),
    .S0_AXI_RRESP   ( s0_axi_rresp    ),
    .S0_AXI_RVALID  ( s0_axi_rvalid   ),
    .S0_AXI_RREADY  ( s0_axi_rready   ),

    .S1_AXI_AWADDR  ( s1_axi_awaddr   ),
    .S1_AXI_AWVALID ( s1_axi_awvalid  ),
    .S1_AXI_AWREADY ( s1_axi_awready  ),
    .S1_AXI_WDATA   ( s1_axi_wdata    ),
    .S1_AXI_WSTRB   ( s1_axi_wstrb    ),
    .S1_AXI_WVALID  ( s1_axi_wvalid   ),
    .S1_AXI_WREADY  ( s1_axi_wready   ),
    .S1_AXI_BRESP   ( s1_axi_bresp    ),
    .S1_AXI_BVALID  ( s1_axi_bvalid   ),
    .S1_AXI_BREADY  ( s1_axi_bready   ),
    .S1_AXI_ARADDR  ( s1_axi_araddr   ),
    .S1_AXI_ARVALID ( s1_axi_arvalid  ),
    .S1_AXI_ARREADY ( s1_axi_arready  ),
    .S1_AXI_RDATA   ( s1_axi_rdata    ),
    .S1_AXI_RRESP   ( s1_axi_rresp    ),
    .S1_AXI_RVALID  ( s1_axi_rvalid   ),
    .S1_AXI_RREADY  ( s1_axi_rready   ),

    .S2_AXI_AWADDR  ( s2_axi_awaddr   ),
    .S2_AXI_AWVALID ( s2_axi_awvalid  ),
    .S2_AXI_AWREADY ( s2_axi_awready  ),
    .S2_AXI_WDATA   ( s2_axi_wdata    ),
    .S2_AXI_WSTRB   ( s2_axi_wstrb    ),
    .S2_AXI_WVALID  ( s2_axi_wvalid   ),
    .S2_AXI_WREADY  ( s2_axi_wready   ),
    .S2_AXI_BRESP   ( s2_axi_bresp    ),
    .S2_AXI_BVALID  ( s2_axi_bvalid   ),
    .S2_AXI_BREADY  ( s2_axi_bready   ),
    .S2_AXI_ARADDR  ( s2_axi_araddr   ),
    .S2_AXI_ARVALID ( s2_axi_arvalid  ),
    .S2_AXI_ARREADY ( s2_axi_arready  ),
    .S2_AXI_RDATA   ( s2_axi_rdata    ),
    .S2_AXI_RRESP   ( s2_axi_rresp    ),
    .S2_AXI_RVALID  ( s2_axi_rvalid   ),
    .S2_AXI_RREADY  ( s2_axi_rready   ),

    .S3_AXI_AWADDR  ( s3_axi_awaddr   ),
    .S3_AXI_AWVALID ( s3_axi_awvalid  ),
    .S3_AXI_AWREADY ( s3_axi_awready  ),
    .S3_AXI_WDATA   ( s3_axi_wdata    ),
    .S3_AXI_WSTRB   ( s3_axi_wstrb    ),
    .S3_AXI_WVALID  ( s3_axi_wvalid   ),
    .S3_AXI_WREADY  ( s3_axi_wready   ),
    .S3_AXI_BRESP   ( s3_axi_bresp    ),
    .S3_AXI_BVALID  ( s3_axi_bvalid   ),
    .S3_AXI_BREADY  ( s3_axi_bready   ),
    .S3_AXI_ARADDR  ( s3_axi_araddr   ),
    .S3_AXI_ARVALID ( s3_axi_arvalid  ),
    .S3_AXI_ARREADY ( s3_axi_arready  ),
    .S3_AXI_RDATA   ( s3_axi_rdata    ),
    .S3_AXI_RRESP   ( s3_axi_rresp    ),
    .S3_AXI_RVALID  ( s3_axi_rvalid   ),
    .S3_AXI_RREADY  ( s3_axi_rready   ),

    .S4_AXI_AWADDR  ( s4_axi_awaddr   ),
    .S4_AXI_AWVALID ( s4_axi_awvalid  ),
    .S4_AXI_AWREADY ( s4_axi_awready  ),
    .S4_AXI_WDATA   ( s4_axi_wdata    ),
    .S4_AXI_WSTRB   ( s4_axi_wstrb    ),
    .S4_AXI_WVALID  ( s4_axi_wvalid   ),
    .S4_AXI_WREADY  ( s4_axi_wready   ),
    .S4_AXI_BRESP   ( s4_axi_bresp    ),
    .S4_AXI_BVALID  ( s4_axi_bvalid   ),
    .S4_AXI_BREADY  ( s4_axi_bready   ),
    .S4_AXI_ARADDR  ( s4_axi_araddr   ),
    .S4_AXI_ARVALID ( s4_axi_arvalid  ),
    .S4_AXI_ARREADY ( s4_axi_arready  ),
    .S4_AXI_RDATA   ( s4_axi_rdata    ),
    .S4_AXI_RRESP   ( s4_axi_rresp    ),
    .S4_AXI_RVALID  ( s4_axi_rvalid   ),
    .S4_AXI_RREADY  ( s4_axi_rready   )
);

axi_lite_sram_slave_wrapper #(
    .DATA_WIDTH (32),
    .ADDR_WIDTH (32),
    .MEM_WORDS  (8192),
    .INIT_FILE  ("")
) u_wrap_dram (
    .clk            ( sys_clk           ),
    .rst            ( rst               ),
    // AXI4-Lite slave interface
    .S_AXI_AWADDR   ( s1_axi_awaddr     ),
    .S_AXI_AWVALID  ( s1_axi_awvalid    ),
    .S_AXI_AWREADY  ( s1_axi_awready    ),
    .S_AXI_WDATA    ( s1_axi_wdata      ),
    .S_AXI_WSTRB    ( s1_axi_wstrb      ),
    .S_AXI_WVALID   ( s1_axi_wvalid     ),
    .S_AXI_WREADY   ( s1_axi_wready     ),
    .S_AXI_BRESP    ( s1_axi_bresp      ),
    .S_AXI_BVALID   ( s1_axi_bvalid     ),
    .S_AXI_BREADY   ( s1_axi_bready     ),
    .S_AXI_ARADDR   ( s1_axi_araddr     ),
    .S_AXI_ARVALID  ( s1_axi_arvalid    ),
    .S_AXI_ARREADY  ( s1_axi_arready    ),
    .S_AXI_RDATA    ( s1_axi_rdata      ),
    .S_AXI_RRESP    ( s1_axi_rresp      ),
    .S_AXI_RVALID   ( s1_axi_rvalid     ),
    .S_AXI_RREADY   ( s1_axi_rready     )
);

axi_lite_timer #(
    .C_S_AXI_ADDR_WIDTH (8),
    .C_S_AXI_DATA_WIDTH (32)
) u_axi_timer (
    .s_axi_aclk      ( sys_clk           ),
    .s_axi_aresetn   ( sys_rst_n         ),
    .s_axi_awaddr    ( s2_axi_awaddr[7:0]),
    .s_axi_awvalid   ( s2_axi_awvalid    ),
    .s_axi_awready   ( s2_axi_awready    ),
    .s_axi_wdata     ( s2_axi_wdata      ),
    .s_axi_wstrb     ( s2_axi_wstrb      ),
    .s_axi_wvalid    ( s2_axi_wvalid     ),
    .s_axi_wready    ( s2_axi_wready     ),
    .s_axi_bresp     ( s2_axi_bresp      ),
    .s_axi_bvalid    ( s2_axi_bvalid     ),
    .s_axi_bready    ( s2_axi_bready     ),
    .s_axi_araddr    ( s2_axi_araddr[7:0]),
    .s_axi_arvalid   ( s2_axi_arvalid    ),
    .s_axi_arready   ( s2_axi_arready    ),
    .s_axi_rdata     ( s2_axi_rdata      ),
    .s_axi_rresp     ( s2_axi_rresp      ),
    .s_axi_rvalid    ( s2_axi_rvalid     ),
    .s_axi_rready    ( s2_axi_rready     ),
    .irq             ( timer_irq         )
);

axi_lite_uart #(
    .C_S_AXI_ADDR_WIDTH (12),
    .C_S_AXI_DATA_WIDTH (32)
) u_axi_uart (
    .s_axi_aclk      ( sys_clk            ),
    .s_axi_aresetn   ( sys_rst_n          ),
    .s_axi_awaddr    ( s3_axi_awaddr[11:0]),
    .s_axi_awvalid   ( s3_axi_awvalid     ),
    .s_axi_awready   ( s3_axi_awready     ),
    .s_axi_wdata     ( s3_axi_wdata       ),
    .s_axi_wstrb     ( s3_axi_wstrb       ),
    .s_axi_wvalid    ( s3_axi_wvalid      ),
    .s_axi_wready    ( s3_axi_wready      ),
    .s_axi_bresp     ( s3_axi_bresp       ),
    .s_axi_bvalid    ( s3_axi_bvalid      ),
    .s_axi_bready    ( s3_axi_bready      ),
    .s_axi_araddr    ( s3_axi_araddr[11:0]),
    .s_axi_arvalid   ( s3_axi_arvalid     ),
    .s_axi_arready   ( s3_axi_arready     ),
    .s_axi_rdata     ( s3_axi_rdata       ),
    .s_axi_rresp     ( s3_axi_rresp       ),
    .s_axi_rvalid    ( s3_axi_rvalid      ),
    .s_axi_rready    ( s3_axi_rready      ),
    .irq             ( uart_irq           ),
    .uart_rx         ( uart_rx_i          ),
    .uart_tx         ( uart_tx_o          )
);

endmodule
