`timescale 1ns/1ps

module tb_data_memory_parity;

    logic clk = 0;
    logic rst;
    logic mem_read;
    logic mem_write;
    logic [2:0] funct3;
    logic [31:0] address;
    logic [31:0] write_data;
    logic [31:0] read_data;
    logic valid;
    logic parity_error;

    integer passed = 0;
    integer failed = 0;

    always #5 clk = ~clk;

    data_memory_parity dut (
        .clk(clk),
        .rst(rst),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .funct3(funct3),
        .address(address),
        .write_data(write_data),
        .read_data(read_data),
        .valid(valid),
        .parity_error(parity_error)
    );

    task automatic check_result(
        input string name,
        input logic condition
    );
        if (condition === 1'b1) begin
            passed++;
            $display("[PASS] %s", name);
        end
        else begin
            failed++;
            $display("[FAIL] %s", name);
        end
    endtask

    task automatic store(
        input logic [31:0] addr,
        input logic [31:0] data,
        input logic [2:0] mode
    );
        @(negedge clk);
        address = addr;
        write_data = data;
        funct3 = mode;
        mem_read = 0;
        mem_write = 1;
        @(negedge clk);
        mem_write = 0;
        #1;
    endtask

    task automatic load(
        input logic [31:0] addr,
        input logic [2:0] mode
    );
        @(negedge clk);
        address = addr;
        funct3 = mode;
        mem_write = 0;
        mem_read = 1;
        #1;
    endtask

    initial begin

        rst = 1;
        mem_read = 0;
        mem_write = 0;
        address = 0;
        write_data = 0;
        funct3 = 3'b010;

        repeat (2) @(negedge clk);
        rst = 0;

        // TC01: Reset
        load(0, 3'b010);
        check_result("TC01 Reset integrity",
            valid && !parity_error && read_data == 0);

        // TC02: Normal word access
        store(0, 32'h12345678, 3'b010);
        load(0, 3'b010);
        check_result("TC02 Normal word access",
            valid && !parity_error &&
            read_data == 32'h12345678);

        // TC03: Byte write
        store(1, 32'h000000AB, 3'b000);
        load(0, 3'b010);
        check_result("TC03 Byte write parity",
            valid && !parity_error &&
            read_data == 32'h1234AB78);

        // TC04: Halfword write
        store(2, 32'h0000CDEF, 3'b001);
        load(0, 3'b010);
        check_result("TC04 Halfword write parity",
            valid && !parity_error &&
            read_data == 32'hCDEFAB78);

        // TC05: Single-bit data corruption
        force dut.memory[0] = 32'hCDEFAB79;
        #1;
        check_result("TC05 Single-bit fault detection",
            parity_error && !valid);

        // TC06: Corrupted data blocked
        check_result("TC06 Corrupted data blocked",
            read_data == 0 && !valid);

        // TC07: Unaffected byte remains readable
        load(1, 3'b100);
        check_result("TC07 Unaffected byte access",
            valid && !parity_error &&
            read_data == 32'h000000AB);

        // TC08: Corrupted byte detection
        load(0, 3'b100);
        check_result("TC08 Corrupted byte detection",
            parity_error && !valid);

        release dut.memory[0];

        // TC09: Recovery after rewrite
        store(0, 32'hAABBCCDD, 3'b010);
        load(0, 3'b010);
        check_result("TC09 Recovery after rewrite",
            valid && !parity_error &&
            read_data == 32'hAABBCCDD);

        // TC10: Parity-bit corruption
        store(4, 32'h00000000, 3'b010);
        load(4, 3'b010);

        force dut.parity_memory[1] = 4'b0001;
        #1;
        check_result("TC10 Parity-bit fault detection",
            parity_error && !valid);

        release dut.parity_memory[1];

        // TC11: Recovery after parity fault
        store(4, 32'hFFFFFFFF, 3'b010);
        load(4, 3'b010);
        check_result("TC11 Parity recovery",
            valid && !parity_error &&
            read_data == 32'hFFFFFFFF);

        // TC12: Invalid address
        load(1024, 3'b010);
        check_result("TC12 Invalid address rejection",
            !valid && !parity_error);

        // TC13: Misaligned word
        load(1, 3'b010);
        check_result("TC13 Misaligned word rejection",
            !valid && !parity_error);

        // TC14: Two-bit corruption in same byte
        store(8, 32'h00000000, 3'b010);
        load(8, 3'b010);

        force dut.memory[2] = 32'h00000003;
        #1;

        check_result("TC14 Expected parity limitation",
            valid && !parity_error &&
            read_data == 32'h00000003);

        release dut.memory[2];

        // TC15: Reset after faults
        @(negedge clk);
        rst = 1;
        repeat (2) @(negedge clk);
        rst = 0;

        load(0, 3'b010);
        check_result("TC15 Reset after faults",
            valid && !parity_error && read_data == 0);

        $display("================================");
        $display("MEMORY PARITY VALIDATION");
        $display("Total tests : %0d", passed + failed);
        $display("Passed      : %0d", passed);
        $display("Failed      : %0d", failed);
        $display("================================");

        if (failed != 0)
            $fatal(1, "VALIDATION FAILED");

        $display("ALL TESTS PASSED");
        $finish;

    end

endmodule
