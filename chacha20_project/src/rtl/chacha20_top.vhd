library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity chacha20_top is
    Port (
        clk         : in  STD_LOGIC;
        rst         : in  STD_LOGIC;
        start       : in  STD_LOGIC;
        key_in      : in  STD_LOGIC_VECTOR (255 downto 0);
        nonce_in    : in  STD_LOGIC_VECTOR (95 downto 0);
        counter_in  : in  STD_LOGIC_VECTOR (31 downto 0);
        data_in     : in  STD_LOGIC_VECTOR (511 downto 0);
        data_out    : out STD_LOGIC_VECTOR (511 downto 0);
        valid_out   : out STD_LOGIC
    );
end chacha20_top;

architecture Behavioral of chacha20_top is
    signal keystream : STD_LOGIC_VECTOR (511 downto 0);
    signal core_ready : STD_LOGIC;
begin

    CORE: entity work.chacha20_block
    port map (
        clk => clk,
        rst => rst,
        start => start,
        key => key_in,
        nonce => nonce_in,
        counter => counter_in,
        keystream => keystream,
        ready => core_ready
    );

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                valid_out <= '0';
                data_out <= (others => '0');
            else
                valid_out <= core_ready;
                if core_ready = '1' then
                    data_out <= data_in xor keystream;
                end if;
            end if;
        end if;
    end process;

end Behavioral;