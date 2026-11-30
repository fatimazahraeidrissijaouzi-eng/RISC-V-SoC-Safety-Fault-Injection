`timescale 1ns/1ps

module tb_riscv_soc_parity;

    logic clk = 0;
    logic rst = 1;

    wire uart_tx, uart_rx;
    wire [31:0] pc_debug, instruction_debug;
    wire stall_debug, forwarding_debug;
    wire flush_debug, mmio_stall_debug;

    integer passed = 0;
    integer failed = 0;
    integer parity_events = 0;

    always #500 clk = ~clk;

    assign uart_rx = uart_tx;

    riscv_uart_soc_parity #(
        .CLK_FREQ(1000000),
        .BAUD_RATE(100000)
    ) dut (
        .clk(clk),
        .rst(rst),
        .uart_rx(uart_rx),
        .uart_tx(uart_tx),
        .pc_debug(pc_debug),
        .instruction_debug(instruction_debug),
        .stall_debug(stall_debug),
        .forwarding_debug(forwarding_debug),
        .flush_debug(flush_debug),
        .mmio_stall_debug(mmio_stall_debug)
    );

    function automatic [31:0] enc_addi(
        input [4:0] rd, rs1,
        input [11:0] imm
    );
        enc_addi = {
            imm, rs1, 3'b000,
            rd, 7'b0010011
        };
    endfunction

    function automatic [31:0] enc_sw(
        input [4:0] rs2, rs1,
        input [11:0] imm
    );
        enc_sw = {
            imm[11:5], rs2, rs1,
            3'b010, imm[4:0],
            7'b0100011
        };
    endfunction

    function automatic [31:0] enc_lw(
        input [4:0] rd, rs1,
        input [11:0] imm
    );
        enc_lw = {
            imm, rs1, 3'b010,
            rd, 7'b0000011
        };
    endfunction

    task automatic check(
        input logic condition,
        input string description
    );
        if (condition === 1'b1) begin
            passed = passed + 1;
            $display("[PASS] %s", description);
        end
        else begin
            failed = failed + 1;
            $display("[FAIL] %s", description);
        end
    endtask

    always @(posedge clk) begin
        if (!rst && dut.cpu.parity_error_m)
            parity_events = parity_events + 1;
    end

    initial begin

        #2;

        for (integer k = 0; k < 256; k++)
            dut.cpu.u_imem.memory[k] =
                32'h00000013;

        // x1 = 85
        dut.cpu.u_imem.memory[0] =
            enc_addi(5'd1, 5'd0, 12'd85);

        // Store x1 at address 0
        dut.cpu.u_imem.memory[1] =
            enc_sw(5'd1, 5'd0, 12'd0);

        // Normal load into x2
        dut.cpu.u_imem.memory[2] =
            enc_lw(5'd2, 5'd0, 12'd0);

        // Initialize destination x3
        dut.cpu.u_imem.memory[3] =
            enc_addi(5'd3, 5'd0, 12'd99);

        // Load after fault injection
        dut.cpu.u_imem.memory[40] =
            enc_lw(5'd3, 5'd0, 12'd0);

        // Rewrite corrupted memory
        dut.cpu.u_imem.memory[60] =
            enc_sw(5'd1, 5'd0, 12'd0);

        // Load after recovery
        dut.cpu.u_imem.memory[65] =
            enc_lw(5'd4, 5'd0, 12'd0);

        // Infinite loop
        dut.cpu.u_imem.memory[90] =
            32'h0000006f;

        repeat (5) @(negedge clk);
        rst = 0;

        repeat (20) @(negedge clk);

        check(
            dut.cpu.u_regfile.registers[1] == 32'd85,
            "TC01 CPU initialization"
        );

        check(
            dut.cpu.u_dmem.memory[0] == 32'd85,
            "TC02 Normal memory store"
        );

        check(
            dut.cpu.u_regfile.registers[2] == 32'd85,
            "TC03 Normal memory load"
        );

        check(
            parity_events == 0,
            "TC04 No false parity alarm"
        );

        check(
            dut.cpu.u_regfile.registers[3] == 32'd99,
            "TC05 Destination register initialized"
        );

        // Inject a single-bit memory fault
        dut.cpu.u_dmem.memory[0] =
            dut.cpu.u_dmem.memory[0] ^ 32'h00000001;

        check(
            dut.cpu.u_dmem.memory[0] == 32'd84,
            "TC06 Single-bit fault injected"
        );

        repeat (35) @(negedge clk);

        check(
            parity_events > 0,
            "TC07 CPU memory parity error detected"
        );

        check(
            dut.cpu.u_regfile.registers[3] == 32'd99,
            "TC08 Corrupted register writeback blocked"
        );

        repeat (30) @(negedge clk);

        check(
            dut.cpu.u_dmem.memory[0] == 32'd85,
            "TC09 Memory recovery after rewrite"
        );

        check(
            dut.cpu.u_regfile.registers[4] == 32'd85,
            "TC10 Correct load after recovery"
        );

        check(
            dut.cpu.parity_error_m == 1'b0,
            "TC11 Parity alarm cleared"
        );

        check(
            parity_events == 1,
            "TC12 Exactly one faulty load detected"
        );

        $display("================================");
        $display("SOC PARITY AND FAULT INJECTION");
        $display("Total tests : %0d", passed + failed);
        $display("Passed      : %0d", passed);
        $display("Failed      : %0d", failed);
        $display("Parity events: %0d", parity_events);
        $display("================================");

        if (failed == 0) begin
            $display("ALL SOC PARITY TESTS PASSED");
            $finish;
        end
        else
            $fatal(1, "SOC PARITY TEST FAILED");

    end

endmodule
