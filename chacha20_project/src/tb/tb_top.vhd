library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_chacha20_top is
end tb_chacha20_top;

architecture Behavioral of tb_chacha20_top is
    constant CLK_PERIOD : time    := 10 ns;
    constant N          : integer := 2;

    type data_block_arr is array (0 to N-1) of std_logic_vector(511 downto 0);

    signal clk        : std_logic := '0';
    signal rst        : std_logic := '1';
    signal start      : std_logic := '0';
    signal key_in     : std_logic_vector(255 downto 0) := (others => '0');
    signal nonce_in   : std_logic_vector(95 downto 0) := (others => '0');
    signal data_in    : data_block_arr := (others => (others => '0'));
    signal data_out   : data_block_arr;
    signal valid_out  : std_logic_vector(N-1 downto 0) := (others => '0');
begin

    GEN_DUT_i: for i in 0 to N-1 generate
        DUT_INST: entity work.chacha20_top
            port map (
                clk        => clk,
                rst        => rst,
                start      => start,
                key_in     => key_in,
                nonce_in   => nonce_in,
                counter_in => std_logic_vector(to_unsigned(i, 32)),
                data_in    => data_in(i),
                data_out   => data_out(i),
                valid_out  => valid_out(i)
            );
    end generate;

    clk_process : process
    begin
        while true loop
            clk <= '0';
            wait for CLK_PERIOD/2;
            clk <= '1';
            wait for CLK_PERIOD/2;
        end loop;
    end process;

    stim_proc: process
    begin
        -- Reset aktywny
        rst <= '1';
        wait for 20 ns;
        rst <= '0';
        wait for 20 ns;

        -- Wprowadzenie przykładowych danych
        key_in <= x"7320794D_65726365_656B2074_73692079_72616820_6F742064_6F726220_293A656B";
        nonce_in <= x"766C6661_726C6862_65716276";
        -- TODO for final version need to be updated to uart buffor
        data_in(0) <= x"7369_6854_6E65_7320_636E_6574_6168_2065_6562_2073_6320_6E65_6665_7261_796C_6C75"
                      & x"6972_7720_6E65_7474_206F_7420_746E_6F63_206E_6961_6361_7865_2079_6C74_2065_6E6F";
        data_in(1) <= x"646E_7568_2064_6572_2064_6E61_6E65_7774_6520_7974_7468_6769_4353_4120_6320_4949"
                      & x"6172_6168_7265_7463_6F74_2073_2E6C_6174_6178_4520_796C_7463_7869_7320_6E65_6574";
        -- Start operacji
        start <= '1'; -- rownolegly start obu instancji DUTa
        wait for CLK_PERIOD;
        start <= '0';

        -- Czekaj aż core_ready (valid_out) będzie '1'
        wait until valid_out = std_logic_vector(to_unsigned(2**N - 1, N));
        wait for CLK_PERIOD;
        wait for 50 ns; -- poczekaj chwilę i zakończ
        assert false report "Testbench zakonczony" severity failure;
    end process;

end Behavioral;
