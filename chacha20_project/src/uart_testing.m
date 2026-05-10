%% uart_testing.m  (50 MHz FPGA clock, UART 115200)
% Wysyła blok0 -> odbiera 64 bajty
% Wysyła blok1 -> odbiera 64 bajty
% Wypisuje HEX
clear all
%% KONFIGURACJA
port = "COM6";
        baud = 115200;

bytes_per_block = 64;
perReadTimeout_s = 0.5;
overallTimeout_s = 10;

%% OTWARCIE PORTU
%clear classes

s = serialport(port, baud, ...
    "DataBits", 8, ...
    "Parity", "none", ...
    "StopBits", 1, ...
    "FlowControl", "none");

s.Timeout = perReadTimeout_s;
flush(s);

disp("UART otwarty");

%% PRZYGOTOWANIE WIADOMOSCI (jak w chacha20.m)
msg_txt = 'This sentence has been carefully written to contain exactly one hundred and twenty eight ASCII characters total. Exactly sixteen';
msg_u32 = str2word32(msg_txt);
msg_u8  = typecast(msg_u32, 'uint8');

msg_u8_uart = swap_bytes_per_u32(msg_u8);

assert(numel(msg_u8) == 128, "Wiadomosc musi miec 128 bajtow.");

block0 = msg_u8_uart(1:64).';
block1 = msg_u8_uart(65:128).';

%% OCZEKIWANY CIPHERTEXT (MATLAB)
const = str2word32('expand 32-byte k');
key   = str2word32('My secret key is hard to broke:)');
nonc  = str2word32('aflvbhlrvbqe');

cnt0 = uint32(0);
cnt1 = uint32(1);

chacha_matrix0 = [const; key(1:4); key(5:8); cnt0, nonc];
chacha_matrix1 = [const; key(1:4); key(5:8); cnt1, nonc];

ks0 = chacha_block(chacha_matrix0);
ks1 = chacha_block(chacha_matrix1);

vec32 = [reshape(ks0.', 1, []), reshape(ks1.', 1, [])];
vec8  = typecast(vec32, 'uint8');

expected_cipher = bitxor(msg_u8, vec8);

%% Funkcja pomocnicza: odbiór dokładnie N bajtów (lub timeout globalny)
read_exact = @(N) local_read_exact(s, N, overallTimeout_s);
flush(s);
%% BLOK 0
disp("Wysylam blok 0...");
%;
write(s, block0, "uint8");

disp("Odbieram 64 bajty dla bloku 0...");
rx0 = read_exact(bytes_per_block);
rx0=swap_bytes_per_u32(rx0);
fprintf("Odebrano %d / 64 bajtow (blok 0)\n", numel(rx0));
if numel(rx0) == 64
    rx0_u32_be = bytes_to_u32_be(rx0);
    fprintf("Blok 0 (pierwsze 4 slowa BE): %08X %08X %08X %08X\n", rx0_u32_be(1:4));
end

%% BLOK 1
disp("Wysylam blok 1...");
%flush(s);
write(s, block1, "uint8");

disp("Odbieram 64 bajty dla bloku 1...");
rx1 = read_exact(bytes_per_block);
rx1=swap_bytes_per_u32(rx1);
fprintf("Odebrano %d / 64 bajtow (blok 1)\n", numel(rx1));
if numel(rx1) == 64
    rx1_u32_be = bytes_to_u32_be(rx1);
    fprintf("Blok 1 (pierwsze 4 slowa BE): %08X %08X %08X %08X\n", rx1_u32_be(1:4));
end

%% WYPISZ HEX
disp("Blok 0 RX (HEX):");
local_print_hex(rx0);

disp("Blok 1 RX (HEX):");
local_print_hex(rx1);
disp("Expected cipher:");
local_print_hex(expected_cipher);
%% POROWNANIE Z MATLAB
rx_all = [rx0, rx1];
if numel(rx_all) == 128
    ok = isequal(rx_all, expected_cipher);
    fprintf("Porownanie ciphertextu z MATLAB: %s\n", ternary(ok, "OK", "NIEZGODNE"));

    % opcjonalne odszyfrowanie
    dec = bitxor(rx_all, vec8);
    fprintf("Odszyfrowany tekst: %s\n", char(dec));
else
    disp("Brak pelnych 128 bajtow do porownania.");
end

%% ZAMKNIĘCIE
clear s
disp("UART zamkniety");

%% ===== FUNKCJE LOKALNE =====
function rx = local_read_exact(s, N, overallTimeout_s)
    rx = uint8([]);
    t0 = tic;
    while numel(rx) < N && toc(t0) < overallTimeout_s
        n = s.NumBytesAvailable;
        if n > 0
            n_to_read = min(n, N - numel(rx));
            chunk = read(s, n_to_read, "uint8");
            rx = [rx, reshape(chunk, 1, [])]; %#ok<AGROW>
        else
            pause(0.01);
        end
    end
end

function local_print_hex(v)
    for i = 1:numel(v)
        fprintf("%02X ", v(i));
        if mod(i,16)==0, fprintf("\n"); end
    end
    if mod(numel(v),16)~=0, fprintf("\n"); end
end

function w = bytes_to_u32_be(rx)
    % rx: 1x64 uint8 (MSB-first w kazdym slowie)
    rx = uint8(rx(:));                 % kolumna
    assert(mod(numel(rx),4)==0, "Liczba bajtow musi byc wielokrotnoscia 4.");

    b = reshape(rx, 4, []).';          % Nx4: [b0 b1 b2 b3]
    w = bitshift(uint32(b(:,1)), 24) + ...
        bitshift(uint32(b(:,2)), 16) + ...
        bitshift(uint32(b(:,3)),  8) + ...
                 uint32(b(:,4));
    w = w.';                           % wiersz 1xN
end

function [vector_out] = str2word32(string_in)
    vector_out = uint8(string_in);
    vector_out = typecast(vector_out, 'uint32');
end

function [a,b,c,d] = qr(a, b, c, d)
    a = uint32(mod(uint64(a) + uint64(b), 2^32));
    d = bitxor(a, d);
    d = roll(d, 16);
    c = uint32(mod(uint64(c) + uint64(d), 2^32));
    b = bitxor(b, c);
    b = roll(b, 12);
    a = uint32(mod(uint64(a) + uint64(b), 2^32));
    d = bitxor(a, d);
    d = roll(d,  8);
    c = uint32(mod(uint64(c) + uint64(d), 2^32));
    b = bitxor(b, c);
    b = roll(b,  7);
end

function out = chacha_block(in)
    out = in;

    for i = 1:2:20
        [out(1,1), out(2,1), out(3,1), out(4,1)] = qr(out(1,1), out(2,1), out(3,1), out(4,1));
        [out(1,2), out(2,2), out(3,2), out(4,2)] = qr(out(1,2), out(2,2), out(3,2), out(4,2));
        [out(1,3), out(2,3), out(3,3), out(4,3)] = qr(out(1,3), out(2,3), out(3,3), out(4,3));
        [out(1,4), out(2,4), out(3,4), out(4,4)] = qr(out(1,4), out(2,4), out(3,4), out(4,4));

        [out(1,1), out(2,2), out(3,3), out(4,4)] = qr(out(1,1), out(2,2), out(3,3), out(4,4));
        [out(1,2), out(2,3), out(3,4), out(4,1)] = qr(out(1,2), out(2,3), out(3,4), out(4,1));
        [out(1,3), out(2,4), out(3,1), out(4,2)] = qr(out(1,3), out(2,4), out(3,1), out(4,2));
        [out(1,4), out(2,1), out(3,2), out(4,3)] = qr(out(1,4), out(2,1), out(3,2), out(4,3));
    end

    out = uint32(mod(uint64(out) + uint64(in), 2^32));
end

function [out] = roll(in, shift)
    out = bitor(bitshift(in, shift),bitshift(in,shift-32));
end

function out = ternary(cond, a, b)
    if cond
        out = a;
    else
        out = b;
    end
end

function out = swap_bytes_per_u32(in)
    % in  : 1xN uint8, N % 4 == 0
    % out : 1xN uint8, bajty odwrócone w kazdym slowie 32-bit

    in  = uint8(in(:));          % kolumna
    b   = reshape(in, 4, []).';  % Nx4: [b0 b1 b2 b3]
    b   = b(:, [4 3 2 1]);       % swap bajtow
    out = reshape(b.', 1, []);   % z powrotem 1xN
end
