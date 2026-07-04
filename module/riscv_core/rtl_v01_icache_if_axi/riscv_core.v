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
// Original: toggle led_test when PC == 32'h1000
// PC is read via hierarchical reference from reg_pc inside riscv_cpu.
// This is simulation-safe; for synthesis, add a pc_o port to riscv_cpu.
// =============================================================================
wire [31:0] pc_monitor = u_riscv_cpu.reg_pc0.pc_o;

always @(posedge sys_clk or negedge sys_rst_n) begin
    if (!sys_rst_n)
        led_test <= 1'b1;
    else if (pc_monitor == 32'h1000)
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

wire        clint_msip;
wire        clint_mtip;
wire        plic_meip;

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
    .ext_irq_i  (ext_irq_i),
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
//   Each cache uses its own AXI-Lite master bridge + AXI-Lite SRAM wrapper.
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
    .S_AXI_AWADDR   ( imem_axi_awaddr   ),
    .S_AXI_AWVALID  ( imem_axi_awvalid  ),
    .S_AXI_AWREADY  ( imem_axi_awready  ),
    .S_AXI_WDATA    ( imem_axi_wdata    ),
    .S_AXI_WSTRB    ( imem_axi_wstrb    ),
    .S_AXI_WVALID   ( imem_axi_wvalid   ),
    .S_AXI_WREADY   ( imem_axi_wready   ),
    .S_AXI_BRESP    ( imem_axi_bresp    ),
    .S_AXI_BVALID   ( imem_axi_bvalid   ),
    .S_AXI_BREADY   ( imem_axi_bready   ),
    .S_AXI_ARADDR   ( imem_axi_araddr   ),
    .S_AXI_ARVALID  ( imem_axi_arvalid  ),
    .S_AXI_ARREADY  ( imem_axi_arready  ),
    .S_AXI_RDATA    ( imem_axi_rdata    ),
    .S_AXI_RRESP    ( imem_axi_rresp    ),
    .S_AXI_RVALID   ( imem_axi_rvalid   ),
    .S_AXI_RREADY   ( imem_axi_rready   )
);

// -------------------------- Data RAM path ----------------------------
// riscv_cpu dcache mem-side -> cache_mem_to_axil_master_bridge_v3
//   -> axi_lite_sram_slave_wrapper (u_wrap_dram)

cache_mem_to_axil_master_bridge_v3 u_dmem_axil_bridge (
    .clk            ( sys_clk           ),
    .rst            ( rst               ),
    // cache-side interface
    .mem_rw_flag    ( {2{dmem_addr < 32'h0001_0000}} & dmem_rw_flag      ),
    .mem_addr       ( {17'b0, dmem_addr[14:0]}         ),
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

axi_lite_sram_slave_wrapper #(
    .DATA_WIDTH (32),
    .ADDR_WIDTH (32),
    .MEM_WORDS  (8192),
    .INIT_FILE  ("")
) u_wrap_dram (
    .clk            ( sys_clk           ),
    .rst            ( rst               ),
    // AXI4-Lite slave interface
    .S_AXI_AWADDR   ( dmem_axi_awaddr   ),
    .S_AXI_AWVALID  ( dmem_axi_awvalid  ),
    .S_AXI_AWREADY  ( dmem_axi_awready  ),
    .S_AXI_WDATA    ( dmem_axi_wdata    ),
    .S_AXI_WSTRB    ( dmem_axi_wstrb    ),
    .S_AXI_WVALID   ( dmem_axi_wvalid   ),
    .S_AXI_WREADY   ( dmem_axi_wready   ),
    .S_AXI_BRESP    ( dmem_axi_bresp    ),
    .S_AXI_BVALID   ( dmem_axi_bvalid   ),
    .S_AXI_BREADY   ( dmem_axi_bready   ),
    .S_AXI_ARADDR   ( dmem_axi_araddr   ),
    .S_AXI_ARVALID  ( dmem_axi_arvalid  ),
    .S_AXI_ARREADY  ( dmem_axi_arready  ),
    .S_AXI_RDATA    ( dmem_axi_rdata    ),
    .S_AXI_RRESP    ( dmem_axi_rresp    ),
    .S_AXI_RVALID   ( dmem_axi_rvalid   ),
    .S_AXI_RREADY   ( dmem_axi_rready   )
);

endmodule
