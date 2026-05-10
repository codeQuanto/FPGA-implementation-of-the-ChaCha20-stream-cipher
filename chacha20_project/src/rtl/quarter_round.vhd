library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity quarter_round is
    Port (
        a_in : in  STD_LOGIC_VECTOR (31 downto 0);
        b_in : in  STD_LOGIC_VECTOR (31 downto 0);
        c_in : in  STD_LOGIC_VECTOR (31 downto 0);
        d_in : in  STD_LOGIC_VECTOR (31 downto 0);
        a_out : out STD_LOGIC_VECTOR (31 downto 0);
        b_out : out STD_LOGIC_VECTOR (31 downto 0);
        c_out : out STD_LOGIC_VECTOR (31 downto 0);
        d_out : out STD_LOGIC_VECTOR (31 downto 0)
    );
end quarter_round;

architecture Behavioral of quarter_round is
    
    signal a, b, c, d : unsigned(31 downto 0);
begin
    process(a_in, b_in, c_in, d_in)
        variable va, vb, vc, vd : unsigned(31 downto 0);
    begin
        va := unsigned(a_in);
        vb := unsigned(b_in);
        vc := unsigned(c_in);
        vd := unsigned(d_in);

        -- A += B; D ^= A; D <<<= 16
        va := va + vb;
        vd := vd xor va;
        vd := rotate_left(vd, 16); 

        -- C += D; B ^= C; B <<<= 12
        vc := vc + vd;
        vb := vb xor vc;
        vb := rotate_left(vb, 12); 

        -- A += B; D ^= A; D <<<= 8
        va := va + vb;
        vd := vd xor va;
        vd := rotate_left(vd, 8);  

        --  C += D; B ^= C; B <<<= 7
        vc := vc + vd;
        vb := vb xor vc;
        vb := rotate_left(vb, 7); 

        a_out <= std_logic_vector(va);
        b_out <= std_logic_vector(vb);
        c_out <= std_logic_vector(vc);
        d_out <= std_logic_vector(vd);
    end process;
end Behavioral;