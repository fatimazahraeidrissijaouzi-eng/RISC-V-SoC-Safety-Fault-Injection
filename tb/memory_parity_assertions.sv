`timescale 1ns/1ps

module memory_parity_assertions (
    input logic clk,
    input logic rst,
    input logic mem_read,
    input logic mem_write,
    input logic [2:0] funct3,
    input logic [31:0] address,
    input logic [31:0] read_data,
    input logic valid,
    input logic parity_error,
    input logic access_valid,
    input logic [3:0] parity_mismatch,
    input logic [3:0] byte_mask
);

    // SVA01: Parity fault detection
    SVA01: assert property (
        @(posedge clk) disable iff (rst)
        (mem_read && access_valid &&
        (|(parity_mismatch & byte_mask)))
        |-> parity_error
    ) else $error("SVA01 FAILED");

    // SVA02: Invalid corrupted read
    SVA02: assert property (
        @(posedge clk) disable iff (rst)
        parity_error |-> !valid
    ) else $error("SVA02 FAILED");

    // SVA03: Block corrupted data
    SVA03: assert property (
        @(posedge clk) disable iff (rst)
        parity_error |-> (read_data == 32'b0)
    ) else $error("SVA03 FAILED");

    // SVA04: Valid fault-free read
    SVA04: assert property (
        @(posedge clk) disable iff (rst)
        (mem_read && access_valid &&
        !(|(parity_mismatch & byte_mask)))
        |-> (valid && !parity_error)
    ) else $error("SVA04 FAILED");

    // SVA05: Invalid address rejection
    SVA05: assert property (
        @(posedge clk) disable iff (rst)
        ((mem_read || mem_write) &&
        address >= 32'd1024)
        |-> !valid
    ) else $error("SVA05 FAILED");

    // SVA06: Misaligned access rejection
    SVA06: assert property (
        @(posedge clk) disable iff (rst)
        ((mem_read || mem_write) &&
        (((funct3 == 3'b010) &&
          (address[1:0] != 2'b00)) ||
         (((funct3 == 3'b001) ||
           (funct3 == 3'b101)) &&
          address[0])))
        |-> !valid
    ) else $error("SVA06 FAILED");

    // SVA07: Reset behavior
    SVA07: assert property (
        @(posedge clk)
        rst |-> !parity_error
    ) else $error("SVA07 FAILED");

    // SVA08: No false parity alarm
    SVA08: assert property (
        @(posedge clk) disable iff (rst)
        !mem_read |-> !parity_error
    ) else $error("SVA08 FAILED");

    // Coverage of fault detection
    COV01: cover property (
        @(posedge clk) disable iff (rst)
        parity_error
    );

    // Coverage of valid reads
    COV02: cover property (
        @(posedge clk) disable iff (rst)
        mem_read && valid && !parity_error
    );

    // Coverage of rejected accesses
    COV03: cover property (
        @(posedge clk) disable iff (rst)
        (mem_read || mem_write) && !valid
    );

endmodule

bind data_memory_parity
    memory_parity_assertions parity_sva (
        .clk(clk),
        .rst(rst),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .funct3(funct3),
        .address(address),
        .read_data(read_data),
        .valid(valid),
        .parity_error(parity_error),
        .access_valid(access_valid),
        .parity_mismatch(parity_mismatch),
        .byte_mask(byte_mask)
    );
