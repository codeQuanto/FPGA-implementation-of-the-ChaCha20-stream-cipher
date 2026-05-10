library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_chacha_wrapper is
  generic (
    g_CLKS_PER_BIT : integer := 434
  );
  port (
    clk        : in  std_logic;
    rst        : in  std_logic;

    uart_rxd   : in  std_logic;
    uart_txd   : out std_logic
  );
end entity;

architecture rtl of uart_chacha_wrapper is

-- Clocking Wizard outputs
signal clk_50     : std_logic;
signal clk_locked : std_logic;

-- wewnętrzny reset zsynchronizowany z zegarem 50 MHz
signal rst_int    : std_logic;

  -- UART RX
  signal rx_dv   : std_logic;
  signal rx_byte : std_logic_vector(7 downto 0);

  -- UART TX
  signal tx_dv     : std_logic := '0';
  signal tx_byte   : std_logic_vector(7 downto 0) := (others => '0');
  signal tx_active : std_logic;
  signal tx_done   : std_logic;

  -- ChaCha20
  signal start      : std_logic := '0';

  -- KEY/NONCE stałe (zgodne z TB)
  constant C_KEY   : std_logic_vector(255 downto 0) := x"7320794D_65726365_656B2074_73692079_72616820_6F742064_6F726220_293A656B";
  constant C_NONCE : std_logic_vector(95 downto 0)  := x"766C6661_726C6862_65716276";

  signal key_in     : std_logic_vector(255 downto 0) := C_KEY;
  signal nonce_in   : std_logic_vector(95 downto 0)  := C_NONCE;

  -- counter startuje od 0 i inkrementuje po KAŻDYM bloku 512b (po valid_out)
  signal counter_reg : unsigned(31 downto 0) := (others => '0');
  signal counter_in  : std_logic_vector(31 downto 0) := (others => '0');

  signal data_in    : std_logic_vector(511 downto 0) := (others => '0');
  signal data_out   : std_logic_vector(511 downto 0);
  signal valid_out  : std_logic;

  signal out_buf : std_logic_vector(511 downto 0) := (others => '0');

  signal tx_kick : std_logic := '0';


  type t_state is (
    S_RX_DATA,
    S_START, S_WAIT_VALID,
    S_TX_DATA
  );
  signal state : t_state := S_RX_DATA;

  signal rx_count : integer range 0 to 63 := 0;
  signal tx_count : integer range 0 to 63 := 0;


 

begin


  counter_in <= std_logic_vector(counter_reg);
rst_int <= rst or (not clk_locked);



U_CLKWIZ : entity work.clk_wiz_0
  port map (
    clk_in1  => clk,        -- 100 MHz z pinu
    reset    => rst,        -- reset zewnętrzny
    clk_out1 => clk_50,     -- 50 MHz
    locked   => clk_locked
  );


  U_RX: entity work.UART_RX
    generic map ( g_CLKS_PER_BIT => g_CLKS_PER_BIT )
    port map (
      i_Clk       => clk_50,
      i_RX_Serial => uart_rxd,
      o_RX_DV     => rx_dv,
      o_RX_Byte   => rx_byte
    );

  U_TX: entity work.UART_TX
    generic map ( g_CLKS_PER_BIT => g_CLKS_PER_BIT )
    port map (
      i_Clk       => clk_50,
      i_TX_DV     => tx_dv,
      i_TX_Byte   => tx_byte,
      o_TX_Active => tx_active,
      o_TX_Serial => uart_txd,
      o_TX_Done   => tx_done
    );

  U_CHACHA: entity work.chacha20_top
    port map (
      clk        => clk_50,
      rst        => rst_int,
      start      => start,
      key_in     => key_in,
      nonce_in   => nonce_in,
      counter_in => counter_in,
      data_in    => data_in,
      data_out   => data_out,
      valid_out  => valid_out
    );

  process(clk_50)
  begin
    if rising_edge(clk_50) then
      if rst_int='1' then
        state <= S_RX_DATA;
        rx_count <= 0;
        tx_count <= 0;
        start <= '0';
        tx_dv <= '0';

        data_in <= (others=>'0');
        out_buf <= (others=>'0');

        counter_reg <= (others => '0'); 

      else
        -- domyślnie impulsy 1-taktowe
        start <= '0';
        tx_dv <= '0';

        case state is

          when S_RX_DATA =>
            if rx_dv='1' then
              data_in((511-rx_count*8) downto (504-rx_count*8))<= rx_byte;
              if rx_count = 63 then
                rx_count <= 0;
                state <= S_START;
              else
                rx_count <= rx_count + 1;
              end if;
            end if;

          when S_START =>
            start <= '1';       -- 1 takt
            state <= S_WAIT_VALID;

          when S_WAIT_VALID =>
            if valid_out='1' then
              out_buf <= data_out;

              -- inkrementacja countera po przetworzeniu bloku 512b
              counter_reg <= counter_reg + 1;

              tx_count <= 0;
              state <= S_TX_DATA;
              tx_kick <= '1';--sygnał do wysłania pierwszego bajtu
            end if;


            when S_TX_DATA =>
              tx_dv <= '0';

              if tx_done = '1' or tx_kick = '1' then
                tx_byte <= out_buf(511 - tx_count*8 downto 504 - tx_count*8);
                tx_dv   <= '1';  -- dokładnie 1 impuls na bajt
                tx_kick <= '0';
                if tx_count = 63 then
                  tx_count <= 0;
                  rx_count <= 0;
                  state    <= S_RX_DATA;
                else
                  tx_count <= tx_count + 1;
                end if;
              
              end if;
              
          when others =>
            state <= S_RX_DATA;

        end case;
      end if;
    end if;
  end process;

end architecture;
