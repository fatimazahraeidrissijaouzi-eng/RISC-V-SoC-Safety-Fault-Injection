
`timescale 1ns/1ps

module tb_uart_axi4_lite_edge_cases;

    localparam [1:0] OKAY   = 2'b00;
    localparam [1:0] SLVERR = 2'b10;
    localparam [1:0] DECERR = 2'b11;

    logic clk = 0;
    logic rstn = 0;

    always #5 clk = ~clk;

    logic [31:0] awaddr = 0;
    logic [31:0] wdata = 0;
    logic [31:0] araddr = 0;
    logic [3:0] wstrb = 0;

    logic awvalid = 0;
    logic wvalid = 0;
    logic bready = 0;
    logic arvalid = 0;
    logic rready = 0;

    wire awready;
    wire wready;
    wire bvalid;
    wire arready;
    wire rvalid;

    wire [1:0] bresp;
    wire [1:0] rresp;
    wire [31:0] rdata;

    wire tx;
    wire rx = 1'b1;

    integer checks = 0;
    integer errors = 0;

    // ========================================
    // DUT : UART AXI4-Lite
    // ========================================

    uart_axi4_lite #(
        .CLK_FREQ(1000000),
        .BAUD_RATE(100000)
    ) dut (
        .aclk(clk),
        .aresetn(rstn),

        .s_axi_awaddr(awaddr),
        .s_axi_awvalid(awvalid),
        .s_axi_awready(awready),

        .s_axi_wdata(wdata),
        .s_axi_wstrb(wstrb),
        .s_axi_wvalid(wvalid),
        .s_axi_wready(wready),

        .s_axi_bresp(bresp),
        .s_axi_bvalid(bvalid),
        .s_axi_bready(bready),

        .s_axi_araddr(araddr),
        .s_axi_arvalid(arvalid),
        .s_axi_arready(arready),

        .s_axi_rdata(rdata),
        .s_axi_rresp(rresp),
        .s_axi_rvalid(rvalid),
        .s_axi_rready(rready),

        .uart_tx(tx),
        .uart_rx(rx)
    );

    // ========================================
    // VERIFICATION AUTOMATIQUE
    // ========================================

    task automatic check(
        input bit condition,
        input string name
    );
        begin
            checks++;

            if (condition)
                $display("[PASS] %s", name);
            else begin
                errors++;
                $display("[FAIL] %s", name);
            end
        end
    endtask

    // Timeout global
    initial begin
        #1000000;
        $fatal(1, "TIMEOUT GLOBAL : transaction AXI bloquee");
    end

    // ========================================
    // ENVOI ADRESSE ECRITURE
    // ========================================

    task automatic send_aw(
        input logic [31:0] addr
    );
        begin
            @(negedge clk);
            awaddr = addr;
            awvalid = 1;

            do @(posedge clk);
            while (awready !== 1'b1);

            @(negedge clk);
            awvalid = 0;
        end
    endtask

    // ========================================
    // ENVOI DONNEES ECRITURE
    // ========================================

    task automatic send_w(
        input logic [31:0] data,
        input logic [3:0] strb
    );
        begin
            @(negedge clk);
            wdata = data;
            wstrb = strb;
            wvalid = 1;

            do @(posedge clk);
            while (wready !== 1'b1);

            @(negedge clk);
            wvalid = 0;
        end
    endtask

    // ========================================
    // REPONSE ECRITURE
    // ========================================

    task automatic get_b(
        input logic [1:0] expected,
        input string name
    );
        begin
            bready = 0;

            do @(negedge clk);
            while (bvalid !== 1'b1);

            check(bresp === expected, name);

            bready = 1;
            @(posedge clk);
            @(negedge clk);
            bready = 0;
        end
    endtask

    // ========================================
    // TRANSACTION ECRITURE COMPLETE
    // ========================================

    task automatic write_axi(
        input logic [31:0] addr,
        input logic [31:0] data,
        input logic [3:0] strb,
        input logic [1:0] expected,
        input string name
    );
        begin
            fork
                send_aw(addr);
                send_w(data, strb);
            join

            get_b(expected, name);
        end
    endtask

    // ========================================
    // TRANSACTION LECTURE COMPLETE
    // ========================================

    task automatic read_axi(
        input logic [31:0] addr,
        input logic [1:0] expected,
        input string name
    );
        begin
            @(negedge clk);
            araddr = addr;
            arvalid = 1;

            do @(posedge clk);
            while (arready !== 1'b1);

            @(negedge clk);
            arvalid = 0;

            do @(negedge clk);
            while (rvalid !== 1'b1);

            check(rresp === expected, name);

            rready = 1;
            @(posedge clk);
            @(negedge clk);
            rready = 0;
        end
    endtask

    // ========================================
    // TESTS PRINCIPAUX
    // ========================================

    initial begin

        repeat (5) @(negedge clk);
        rstn = 1;

        repeat (2) @(negedge clk);

        $display("==================================");
        $display("ETAPE 31.3 : AXI4-Lite Edge Cases");
        $display("==================================");

        // TEST 1 : Lectures valides

        read_axi(
            32'h0000000C, OKAY,
            "CONTROL : lecture valide"
        );

        check(
            rdata[0] === 1'b1,
            "UART activee apres reset"
        );

        read_axi(
            32'h00000008, OKAY,
            "STATUS : lecture valide"
        );

        // TEST 2 : Adresses incorrectes

        read_axi(
            32'h00000001, DECERR,
            "Lecture adresse non alignee"
        );

        read_axi(
            32'h00000010, DECERR,
            "Lecture registre inexistant"
        );

        read_axi(
            32'h0000010C, DECERR,
            "Lecture hors espace UART"
        );

        write_axi(
            32'h00000001, 32'h55, 4'hF,
            DECERR, "Ecriture non alignee"
        );

        write_axi(
            32'h00000010, 32'h55, 4'hF,
            DECERR, "Ecriture registre inexistant"
        );

        write_axi(
            32'h0000010C, 32'h55, 4'hF,
            DECERR, "Ecriture hors espace UART"
        );

        // TEST 3 : Registre en lecture seule

        write_axi(
            32'h00000004, 32'h55, 4'hF,
            SLVERR, "RX_DATA en lecture seule"
        );

        // TEST 4 : Desactivation UART

        write_axi(
            32'h0000000C, 32'h0, 4'h1,
            OKAY, "Desactiver UART"
        );

        read_axi(
            32'h0000000C, OKAY,
            "Relire CONTROL"
        );

        check(
            rdata[0] === 1'b0,
            "UART effectivement desactivee"
        );

        write_axi(
            32'h00000000, 32'h55, 4'h1,
            SLVERR,
            "TX refusee quand UART desactivee"
        );

        // TEST 5 : WSTRB

        write_axi(
            32'h0000000C, 32'h1, 4'h0,
            OKAY, "WSTRB=0 accepte sans effet"
        );

        read_axi(
            32'h0000000C, OKAY,
            "Relire CONTROL apres WSTRB=0"
        );

        check(
            rdata[0] === 1'b0,
            "WSTRB=0 ne change pas CONTROL"
        );

        // ====================================
        // TEST 6 : AW AVANT W
        // ====================================

        send_aw(32'h0000000C);

        repeat (3) @(negedge clk);

        check(
            bvalid === 1'b0,
            "Pas de BVALID avant reception W"
        );

        send_w(32'h1, 4'h1);

        get_b(
            OKAY,
            "AW puis W : reponse OKAY"
        );

        read_axi(
            32'h0000000C, OKAY,
            "CONTROL apres AW puis W"
        );

        check(
            rdata[0] === 1'b1,
            "AW puis W : donnees appliquees"
        );

        // ====================================
        // TEST 7 : W AVANT AW
        // ====================================

        send_w(32'h0, 4'h1);

        repeat (3) @(negedge clk);

        check(
            bvalid === 1'b0,
            "Pas de BVALID avant reception AW"
        );

        send_aw(32'h0000000C);

        get_b(
            OKAY,
            "W puis AW : reponse OKAY"
        );

        read_axi(
            32'h0000000C, OKAY,
            "CONTROL apres W puis AW"
        );

        check(
            rdata[0] === 1'b0,
            "W puis AW : donnees appliquees"
        );

        // ====================================
        // TEST 8 : BACKPRESSURE ECRITURE
        // ====================================

        fork
            send_aw(32'h0000000C);
            send_w(32'h1, 4'h1);
        join

        do @(negedge clk);
        while (bvalid !== 1'b1);

        begin : b_stall

            logic [1:0] saved_bresp;
            saved_bresp = bresp;

            repeat (4) begin
                @(negedge clk);

                check(
                    bvalid === 1'b1 &&
                    bresp === saved_bresp,
                    "BVALID/BRESP stables sous backpressure"
                );

                check(
                    awready === 1'b0 &&
                    wready === 1'b0,
                    "Nouvelle ecriture bloquee"
                );
            end
        end

        bready = 1;
        @(posedge clk);
        @(negedge clk);
        bready = 0;

        check(
            bvalid === 1'b0,
            "BVALID libere apres BREADY"
        );

        // ====================================
        // TEST 9 : BACKPRESSURE LECTURE
        // ====================================

        @(negedge clk);
        araddr = 32'h0000000C;
        arvalid = 1;

        do @(posedge clk);
        while (arready !== 1'b1);

        @(negedge clk);
        arvalid = 0;

        do @(negedge clk);
        while (rvalid !== 1'b1);

        begin : r_stall

            logic [31:0] saved_rdata;
            logic [1:0] saved_rresp;

            saved_rdata = rdata;
            saved_rresp = rresp;

            repeat (4) begin
                @(negedge clk);

                check(
                    rvalid === 1'b1 &&
                    rdata === saved_rdata &&
                    rresp === saved_rresp,
                    "RVALID/RDATA/RRESP stables"
                );

                check(
                    arready === 1'b0,
                    "Nouvelle lecture bloquee"
                );
            end
        end

        rready = 1;
        @(posedge clk);
        @(negedge clk);
        rready = 0;

        check(
            rvalid === 1'b0,
            "RVALID libere apres RREADY"
        );

        // ====================================
        // RESULTATS FINAUX
        // ====================================

        $display("====================================");
        $display(
            "Checks = %0d | Errors = %0d",
            checks, errors
        );

        if (errors == 0)
            $display(
                "ETAPE 31.3 : TOUS LES TESTS REUSSIS"
            );
        else
            $display(
                "ETAPE 31.3 : ECHEC"
            );

        $display("====================================");

        if (errors != 0)
            $fatal(
                1,
                "AXI4-Lite edge cases : %0d erreurs",
                errors
            );

        $finish;

    end

endmodule
