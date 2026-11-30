`timescale 1ns/1ps

module data_memory_parity (
    input  logic        clk,
    input  logic        rst,
    input  logic        mem_read,
    input  logic        mem_write,
    input  logic [2:0]  funct3,
    input  logic [31:0] address,
    input  logic [31:0] write_data,
    output logic [31:0] read_data,
    output logic        valid,
    output logic        parity_error
);

    logic [31:0] memory [0:255];
    logic [3:0] parity_memory [0:255];

    logic [7:0] word_index;
    logic [1:0] byte_offset;
    logic [31:0] selected_word;
    logic [7:0] selected_byte;
    logic [15:0] selected_half;
    logic [3:0] calculated_parity;
    logic [3:0] parity_mismatch;
    logic [3:0] byte_mask;
    logic access_valid;

    integer i;
    integer b;

    assign word_index = address[9:2];
    assign byte_offset = address[1:0];

    assign selected_word = memory[word_index];

    assign selected_byte =
        selected_word[byte_offset*8 +: 8];

    assign selected_half =
        selected_word[byte_offset[1]*16 +: 16];

    assign calculated_parity = {
        ^selected_word[31:24],
        ^selected_word[23:16],
        ^selected_word[15:8],
        ^selected_word[7:0]
    };

    assign parity_mismatch =
        calculated_parity ^ parity_memory[word_index];

    always_comb begin
        access_valid = 1'b1;
        byte_mask = 4'b0000;

        if (mem_read || mem_write) begin
            if (address >= 32'd1024)
                access_valid = 1'b0;
            else begin
                case (funct3)

                    3'b000, 3'b100: begin
                        byte_mask = 4'b0001 << byte_offset;
                    end

                    3'b001, 3'b101: begin
                        access_valid = !byte_offset[0];

                        byte_mask = byte_offset[1] ?
                            4'b1100 : 4'b0011;
                    end

                    3'b010: begin
                        access_valid =
                            (byte_offset == 2'b00);

                        byte_mask = 4'b1111;
                    end

                    default:
                        access_valid = 1'b0;

                endcase

                if (mem_write &&
                    (funct3 == 3'b100 ||
                     funct3 == 3'b101))
                    access_valid = 1'b0;
            end
        end
    end

    assign parity_error =
        !rst && mem_read && access_valid &&
        (|(parity_mismatch & byte_mask));

    assign valid =
        access_valid && !parity_error;

    always_comb begin
        read_data = 32'b0;

        if (mem_read && valid) begin
            case (funct3)

                3'b000:
                    read_data = {
                        {24{selected_byte[7]}},
                        selected_byte
                    };

                3'b001:
                    read_data = {
                        {16{selected_half[15]}},
                        selected_half
                    };

                3'b010:
                    read_data = selected_word;

                3'b100:
                    read_data = {24'b0, selected_byte};

                3'b101:
                    read_data = {16'b0, selected_half};

                default:
                    read_data = 32'b0;

            endcase
        end
    end

    always_ff @(posedge clk or posedge rst) begin

        if (rst) begin
            for (i = 0; i < 256; i = i + 1) begin
                memory[i] <= 32'b0;
                parity_memory[i] <= 4'b0;
            end
        end

        else if (mem_write && valid) begin

            case (funct3)

                // Store Byte
                3'b000: begin

                    memory[word_index]
                        [byte_offset*8 +: 8]
                        <= write_data[7:0];

                    parity_memory[word_index]
                        [byte_offset]
                        <= ^write_data[7:0];

                end

                // Store Halfword
                3'b001: begin

                    memory[word_index]
                        [byte_offset[1]*16 +: 16]
                        <= write_data[15:0];

                    parity_memory[word_index]
                        [byte_offset[1]*2 +: 2]
                        <= {
                            ^write_data[15:8],
                            ^write_data[7:0]
                        };

                end

                // Store Word
                3'b010: begin

                    memory[word_index] <= write_data;

                    for (b = 0; b < 4; b = b + 1)
                        parity_memory[word_index][b]
                            <= ^write_data[b*8 +: 8];

                end

                default: begin
                end

            endcase
        end
    end

endmodule
