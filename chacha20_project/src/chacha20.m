clearvars;

% tworzenie macierzy wejściowej
% const
const = str2word32('expand 32-byte k');

% key
% dla przykładu klucz też będzie wygenerowany na podstawie ciągu znaków ASCII
% niech będzie to: "My secret key is hard to broke:)"
key = str2word32('My secret key is hard to broke:)');

% nonc
% dla przykładu niech będzie też wygenerowany na podstawie ciągu znaków
nonc = str2word32('aflvbhlrvbqe');

% counter
cnt = uint32(0);

% utworzenie macierzy wejsciowej
chacha_matrix = [const; key(1:4); key(5:8) ;cnt, nonc];

% chacha20
chacha_matrix = chacha_block(chacha_matrix);

% zmiana macierzy wyjściowej na wektor 32-bitowych słów
vec32 = reshape(chacha_matrix.', 1, []);

% obsługa drugiego bloku - można zamknąć ten kod w funkcji
cnt = cnt + 1;
% utworzenie macierzy wejsciowej
chacha_matrix = [const; key(1:4); key(5:8) ;cnt, nonc];
% chacha20
chacha_matrix = chacha_block(chacha_matrix);
% zmiana macierzy wyjściowej na wektor 32-bitowych słów, a potem na wektor
% bajtów
vec32 = [vec32,reshape(chacha_matrix.', 1, [])];
vec8 = typecast(vec32, 'uint8');

message = str2word32('This sentence has been carefully written to contain exactly one hundred and twenty eight ASCII characters total. Exactly sixteen');
encrypted_message_to_compare = bitxor(message, vec32);

message = typecast(message, 'uint8');
encrypted_message_to_disp = bitxor(message, vec8);

fprintf("Original message:  %s\n", message);
fprintf("Encrypted message: %s\n", matlab.net.base64encode(encrypted_message_to_disp)); % wyświetlanie zaszyfrowanej wiadomości w formaci base64

% odszyfrowanie wiadomości - do podstawienia output z RTL
message = str2word32(char(encrypted_message_to_disp));
message = typecast(message, 'uint8');
message = bitxor(message, vec8);
fprintf("Decrypted message: %s\n", message);

% This function converts string to vector of 32-bit words based on ASCII
% codes
function [vector_out] = str2word32(string_in)
    vector_out = uint8(string_in);               % zmiana tekstu na bajty
    vector_out = typecast(vector_out, 'uint32'); % zmiana na słowa 32-bitowe
end

% This function represents one quarter-round for chacha20 algorithm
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

% This function represents chacha20 algorythm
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

% This function rolls bits left
function [out] = roll(in, shift)
    out = bitor(bitshift(in, shift),bitshift(in,shift-32));
end