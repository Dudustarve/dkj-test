//============================================================================
// Module: sim_sram_model
//
// 功能：工业风格的同步单端口 SRAM 仿真模型
//       用于被 AXI-Lite slave wrapper 实例化
//
// 设计要点：
//   - 工业界常见 SRAM macro 风格端口：csb / web / wmask / addr / din / dout
//   - 无请求/响应握手，纯同步时序
//   - 读时序：csb=0, web=1 的上升沿采样 addr → 下一周期 dout 输出数据
//             （固定 1-cycle 读延迟）
//   - 写时序：csb=0, web=0 的上升沿完成写入，按 wmask(active-low) 分字节更新
//   - 地址输入为 word index，不是 byte address（wrapper 负责转换）
//   - 支持 $readmemh 初始化
//   - memory array 通过 initial 块清零（仿真稳定）
//   - dout 在 reset 时清零
//   - 数据宽度 32-bit
//
// wmask 约定（active-low，贴近工业 SRAM macro 的 BWEN 风格）：
//   - wmask[i] = 0 → 第 i 个字节允许写入
//   - wmask[i] = 1 → 第 i 个字节屏蔽（不写）
//   - wrapper 负责将 AXI WSTRB(active-high) 取反后传入
//============================================================================

module sim_sram_model #(
    parameter DATA_WIDTH = 32,          // 数据宽度（bit）
    parameter ADDR_WIDTH = 10,          // word index 宽度（bit）
    parameter MEM_WORDS  = 1024,        // memory 深度，以 word 为单位
    parameter INIT_FILE  = ""           // 可选初始化文件路径，非空时使用 $readmemh
) (
    input                           clk,
    input                           rst,

    input                           csb,    // active-low chip select: 0=选中, 1=未选中
    input                           web,    // active-low write enable: 0=写, 1=读
    input      [DATA_WIDTH/8-1:0]   wmask,  // active-low byte write mask: 0=允许写, 1=屏蔽
    input      [ADDR_WIDTH-1:0]     addr,   // word index
    input      [DATA_WIDTH-1:0]     din,    // 写数据输入
    output reg [DATA_WIDTH-1:0]     dout    // 读数据输出（固定隔 1 拍有效）
);

    // ==================================================================
    // 内部 memory array
    //   名称为 mem_array 以便 testbench 通过层次路径访问：
    //   TB.U_CHIP_TOP.u_riscv_core.u_wrap_iram.u_ram_8192_32.mem_array[i]
    // ==================================================================
    reg [DATA_WIDTH-1:0] mem_array [0:MEM_WORDS-1];

    // ==================================================================
    // 同步读写逻辑
    //
    // 在 clk 上升沿采样 csb / web / addr / din / wmask：
    //   - csb=0, web=0 → 写操作：按 wmask(active-low) 分字节写入 mem[addr]
    //   - csb=0, web=1 → 读操作：下一拍 dout 输出 mem[addr]
    //   - csb=1         → 不操作，dout 保持上一次值
    //
    // 读延迟固定为 1 个时钟周期。
    // ==================================================================
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            dout <= {DATA_WIDTH{1'b0}};
        end else begin
            if (!csb) begin
                if (!web) begin
                    // ---- 写操作 ----
                    // wmask active-low: 0=允许写该字节
                    if (!wmask[0]) mem_array[addr][ 7: 0] <= din[ 7: 0];
                    if (!wmask[1]) mem_array[addr][15: 8] <= din[15: 8];
                    if (!wmask[2]) mem_array[addr][23:16] <= din[23:16];
                    if (!wmask[3]) mem_array[addr][31:24] <= din[31:24];
                end else begin
                    // ---- 读操作 ----
                    // 采样 addr，下一拍 dout 输出
                    dout <= mem_array[addr];
                end
            end
            // csb=1 时 dout 保持上一次值
        end
    end

    // ==================================================================
    // Memory 初始化
    //   - 如果 INIT_FILE 非空，使用 $readmemh 加载
    //   - 否则通过 initial 块清零（仿真稳定，避免 X 传播）
    // ==================================================================
    reg [7:0] imem [0:4*MEM_WORDS-1];
    integer k;

   initial begin
        for (k = 0; k < 4*MEM_WORDS; k = k + 1) begin
            imem[k][7:0] = 8'b0;
        end
        if (INIT_FILE != "") begin : gen_init_file begin
                $readmemh(INIT_FILE, imem);
                for (k=0; k<MEM_WORDS; k=k+1) begin
                    mem_array[k][00+7:00] = imem[k*4+0];
                    mem_array[k][08+7:08] = imem[k*4+1];
                    mem_array[k][16+7:16] = imem[k*4+2];
                    mem_array[k][24+7:24] = imem[k*4+3];
                end
            end
        end else begin : gen_init_zero
            for (k = 0; k < MEM_WORDS; k = k + 1) begin
                mem_array[k] = {DATA_WIDTH{1'b0}};
            end
        end
   end

endmodule
