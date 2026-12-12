`timescale 1ns / 100ps

module bench_max7219_graphics;

    reg clk = 1'b0;
    reg resetn = 1'b0;

    always #18.52 clk = ~clk;

    // SPI Flash
    wire spi_clk;
    wire spi_mosi;
    wire spi_miso;
    wire spi_cs_n;

    // MAX7219
    wire MAX7219_DIN;
    wire MAX7219_CLK;
    wire MAX7219_CS;

    // Sistema integrado KUBIX
    SOC #(
        .UART_CLK_FREQ(27000000)
    ) dut (
        .clk(clk),
        .resetn(resetn),
        .RXD(1'b1),
        .nes_data(1'b1),
        .ps2_clk(1'b1),
        .ps2_dat(1'b1),

        .spi_clk(spi_clk),
        .spi_mosi(spi_mosi),
        .spi_miso(spi_miso),
        .spi_cs_n(spi_cs_n),

        .MAX7219_DIN(MAX7219_DIN),
        .MAX7219_CLK(MAX7219_CLK),
        .MAX7219_CS(MAX7219_CS)
    );

    // Modelo de memoria Flash
    bench_spi_flash_model flash_model (
        .CLK(spi_clk),
        .CS_N(spi_cs_n),
        .MOSI(spi_mosi),
        .MISO(spi_miso)
    );

    // Variables de verificacion
    reg [63:0] received = 64'b0;
    reg [63:0] expected [0:37];

    reg frame_active = 1'b0;

    integer bit_count = 0;
    integer frame_count = 0;
    integer pass_count = 0;
    integer fail_count = 0;
    integer i;

    // Tramas esperadas
    initial begin

        // Inicializacion automatica
        expected[0]  = 64'h0C000C000C000C00;
        expected[1]  = 64'h0F000F000F000F00;
        expected[2]  = 64'h0900090009000900;
        expected[3]  = 64'h0B070B070B070B07;
        expected[4]  = 64'h0A040A040A040A04;
        expected[5]  = 64'h0100010001000100;
        expected[6]  = 64'h0200020002000200;
        expected[7]  = 64'h0300030003000300;
        expected[8]  = 64'h0400040004000400;
        expected[9]  = 64'h0500050005000500;
        expected[10] = 64'h0600060006000600;
        expected[11] = 64'h0700070007000700;
        expected[12] = 64'h0800080008000800;
        expected[13] = 64'h0C010C010C010C01;

        // Marcador de Pong: 02-01
        expected[14] = 64'h0100010001000100;
        expected[15] = 64'h020302B802390200;
        expected[16] = 64'h03020388032B0300;
        expected[17] = 64'h040204BB04A90400;
        expected[18] = 64'h050205A005290500;
        expected[19] = 64'h060306B8063B0680;
        expected[20] = 64'h0700070007000700;
        expected[21] = 64'h0800080008000800;

        // Evento GOL
        expected[22] = 64'h01E8017D01E40155;
        expected[23] = 64'h02F2024102240255;
        expected[24] = 64'h03E1034103240355;
        expected[25] = 64'h04F4044104240455;
        expected[26] = 64'h05F8055D05240555;
        expected[27] = 64'h06C0064506240655;
        expected[28] = 64'h07E8074507240700;
        expected[29] = 64'h08F2087D08E70855;

        // Recuperacion del marcador
        for (i = 0; i < 8; i = i + 1)
            expected[30 + i] = expected[14 + i];

    end

    // Comienzo de una trama
    always @(negedge MAX7219_CS) begin
        if (resetn) begin
            received = 64'b0;
            bit_count = 0;
            frame_active = 1'b1;
        end
    end

    // Captura de bits SPI
    always @(posedge MAX7219_CLK) begin
        if (frame_active && !MAX7219_CS) begin

            received = {
                received[62:0],
                MAX7219_DIN
            };

            bit_count = bit_count + 1;

        end
    end

    // Verificacion al finalizar cada trama
    always @(posedge MAX7219_CS) begin

        if (frame_active) begin

            frame_active = 1'b0;

            case (frame_count)

                14:
                    $display(
                        "\n--- MARCADOR 02-01 ---"
                    );

                22:
                    $display(
                        "\n--- EVENTO GOL ---"
                    );

                30:
                    $display(
                        "\n--- RECUPERACION MARCADOR ---"
                    );

            endcase

            if (frame_count < 38 &&
                bit_count == 64 &&
                received === expected[frame_count]) begin

                pass_count = pass_count + 1;

                $display(
                    "PASS frame %0d: %016h (%0d bits)",
                    frame_count + 1,
                    received,
                    bit_count
                );

            end else begin

                fail_count = fail_count + 1;

                $display(
                    "FAIL frame %0d: %016h (%0d bits)",
                    frame_count + 1,
                    received,
                    bit_count
                );

                if (frame_count < 38)
                    $display(
                        "Esperado: %016h",
                        expected[frame_count]
                    );

            end

            frame_count = frame_count + 1;

        end

    end

    // Control de la simulacion
    initial begin

        $dumpfile("bench_max7219_graphics.vcd");

        $dumpvars(1, bench_max7219_graphics);
        $dumpvars(1, dut);
        $dumpvars(1, dut.max7219);

        repeat (100) @(negedge clk);

        resetn = 1'b1;

        $display(
            "--- INICIALIZACION DESDE VERILOG ---"
        );

        fork

            begin

                wait (frame_count >= 38);

                repeat (10000) @(posedge clk);

            end

            begin

                repeat (3000000) @(posedge clk);

                $display("TIMEOUT DE SIMULACION");

            end

        join_any

        disable fork;

        $display("\n========== RESUMEN ==========");
        $display("Tramas esperadas : 38");
        $display("Tramas recibidas : %0d", frame_count);
        $display("PASS             : %0d", pass_count);
        $display("FAIL             : %0d", fail_count);

        if (frame_count == 38 &&
            pass_count == 38 &&
            fail_count == 0) begin

            $display("MAX7219 GRAPHICS: PASS");

            $finish;

        end else begin

            $display(
                "Direccion CPU: %08h",
                dut.mem_addr
            );

            $fatal(1, "MAX7219 GRAPHICS: FAIL");

        end

    end

endmodule
