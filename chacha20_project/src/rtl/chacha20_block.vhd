library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity chacha20_block is
    Port (
        clk         : in  STD_LOGIC;
        rst         : in  STD_LOGIC;
        start       : in  STD_LOGIC;
        key         : in  STD_LOGIC_VECTOR (255 downto 0);
        nonce       : in  STD_LOGIC_VECTOR (95 downto 0);
        counter     : in  STD_LOGIC_VECTOR (31 downto 0);
        keystream   : out STD_LOGIC_VECTOR (511 downto 0); -- 16 słów po 32 bity
        ready       : out STD_LOGIC
    );
end chacha20_block;

architecture Behavioral of chacha20_block is
    type state_array is array (0 to 15) of std_logic_vector(31 downto 0);
    signal state, init_state, next_state : state_array;

    constant C0 : std_logic_vector(31 downto 0) := x"61707865";
    constant C1 : std_logic_vector(31 downto 0) := x"3320646e";
    constant C2 : std_logic_vector(31 downto 0) := x"79622d32";
    constant C3 : std_logic_vector(31 downto 0) := x"6b206574";

    signal round_ctr : unsigned(4 downto 0); 
    type fsm_state is (IDLE, LOAD, PROCESS_ROUNDS, FINALIZE);
    signal current_state : fsm_state := IDLE;

    type qr_input_array is array (0 to 3) of std_logic_vector(31 downto 0);
    signal qr_a_in, qr_b_in, qr_c_in, qr_d_in : qr_input_array;
    signal qr_a_out, qr_b_out, qr_c_out, qr_d_out : qr_input_array;

begin
    GEN_QR: for i in 0 to 3 generate
        QR_INST: entity work.quarter_round
        port map (
            a_in => qr_a_in(i), b_in => qr_b_in(i), c_in => qr_c_in(i), d_in => qr_d_in(i),
            a_out => qr_a_out(i), b_out => qr_b_out(i), c_out => qr_c_out(i), d_out => qr_d_out(i)
        );
    end generate;

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                current_state <= IDLE;
                round_ctr <= (others => '0');
                ready <= '0';
            else
                case current_state is
                    when IDLE =>
                        ready <= '0';
                        if start = '1' then
                            current_state <= LOAD;
                        end if;
                    when LOAD =>
                        init_state(0) <= C0; init_state(1) <= C1; init_state(2) <= C2; init_state(3) <= C3;
                        init_state(4) <= key(255 downto 224); init_state(5) <= key(223 downto 192);
                        init_state(6) <= key(191 downto 160); init_state(7) <= key(159 downto 128);
                        init_state(8) <= key(127 downto 96);  init_state(9) <= key(95 downto 64);
                        init_state(10) <= key(63 downto 32);  init_state(11) <= key(31 downto 0);
                        init_state(12) <= counter;
                        init_state(13) <= nonce(95 downto 64);
                        init_state(14) <= nonce(63 downto 32);
                        init_state(15) <= nonce(31 downto 0);
                        -- state <= init_state
                        state(0) <= C0; state(1) <= C1; state(2) <= C2; state(3) <= C3;
                        state(4) <= key(255 downto 224); state(5) <= key(223 downto 192);
                        state(6) <= key(191 downto 160); state(7) <= key(159 downto 128);
                        state(8) <= key(127 downto 96);  state(9) <= key(95 downto 64);
                        state(10) <= key(63 downto 32);  state(11) <= key(31 downto 0);
                        state(12) <= counter;
                        state(13) <= nonce(95 downto 64);
                        state(14) <= nonce(63 downto 32);
                        state(15) <= nonce(31 downto 0);
                        round_ctr <= (others => '0');
                        current_state <= PROCESS_ROUNDS;

                    when PROCESS_ROUNDS =>
                        state <= next_state;
                        if round_ctr = 19 then 
                            current_state <= FINALIZE;
                        else
                            round_ctr <= round_ctr + 1;
                        end if;
                    when FINALIZE =>
                        for i in 0 to 15 loop
                            keystream(32*(i+1)-1 downto 32*i) <= std_logic_vector(unsigned(state(15-i)) + unsigned(init_state(15-i)));
                        end loop;
                        ready <= '1';
                        current_state <= IDLE;
                end case;
            end if;
        end if;
    end process;

    process(state, round_ctr, qr_a_out, qr_b_out, qr_c_out, qr_d_out)
    begin
        next_state <= state;
        if (round_ctr(0) = '0') then
            qr_a_in(0) <= state(0); qr_b_in(0) <= state(4); qr_c_in(0) <= state(8); qr_d_in(0) <= state(12);
            qr_a_in(1) <= state(1); qr_b_in(1) <= state(5); qr_c_in(1) <= state(9); qr_d_in(1) <= state(13);
            qr_a_in(2) <= state(2); qr_b_in(2) <= state(6); qr_c_in(2) <= state(10); qr_d_in(2) <= state(14);
            qr_a_in(3) <= state(3); qr_b_in(3) <= state(7); qr_c_in(3) <= state(11); qr_d_in(3) <= state(15);

            next_state(0) <= qr_a_out(0); next_state(4) <= qr_b_out(0); next_state(8) <= qr_c_out(0); next_state(12) <= qr_d_out(0);
            next_state(1) <= qr_a_out(1); next_state(5) <= qr_b_out(1); next_state(9) <= qr_c_out(1); next_state(13) <= qr_d_out(1);
            next_state(2) <= qr_a_out(2); next_state(6) <= qr_b_out(2); next_state(10)<= qr_c_out(2); next_state(14) <= qr_d_out(2);
            next_state(3) <= qr_a_out(3); next_state(7) <= qr_b_out(3); next_state(11)<= qr_c_out(3); next_state(15) <= qr_d_out(3);
        else
            qr_a_in(0) <= state(0); qr_b_in(0) <= state(5); qr_c_in(0) <= state(10); qr_d_in(0) <= state(15);
            qr_a_in(1) <= state(1); qr_b_in(1) <= state(6); qr_c_in(1) <= state(11); qr_d_in(1) <= state(12);
            qr_a_in(2) <= state(2); qr_b_in(2) <= state(7); qr_c_in(2) <= state(8);  qr_d_in(2) <= state(13);
            qr_a_in(3) <= state(3); qr_b_in(3) <= state(4); qr_c_in(3) <= state(9);  qr_d_in(3) <= state(14);

            next_state(0) <= qr_a_out(0); next_state(5) <= qr_b_out(0); next_state(10)<= qr_c_out(0); next_state(15) <= qr_d_out(0);
            next_state(1) <= qr_a_out(1); next_state(6) <= qr_b_out(1); next_state(11)<= qr_c_out(1); next_state(12) <= qr_d_out(1);
            next_state(2) <= qr_a_out(2); next_state(7) <= qr_b_out(2); next_state(8) <= qr_c_out(2); next_state(13) <= qr_d_out(2);
            next_state(3) <= qr_a_out(3); next_state(4) <= qr_b_out(3); next_state(9) <= qr_c_out(3); next_state(14) <= qr_d_out(3);
        end if;
    end process;

end Behavioral;