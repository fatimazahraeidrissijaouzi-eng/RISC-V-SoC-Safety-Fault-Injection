
# ==========================================
# RISC-V + UART - Contraintes temporelles
# Quartus Prime Lite - Cyclone V
# ==========================================

# Horloge principale : 50 MHz (hypothese)
create_clock -name clk -period 20.000 [get_ports {clk}]

# Incertitude de l'horloge
derive_clock_uncertainty

# Reset asynchrone
set_false_path -from [get_ports {rst}]

# UART RX : entree asynchrone
# Exception limitee au premier registre
# du synchroniseur UART
set_false_path -from [get_ports {uart_rx}] -to [get_registers {*rx_meta*}]

# Sorties UART TX et debug :
# Contraintes externes a definir selon la carte FPGA
