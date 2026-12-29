build:
	nasm -f elf64 chess.asm -o chess.o
link:
	ld chess.o libwinfb.so -o chess -L. -lwinfb -rpath '$$ORIGIN' --dynamic-linker /lib64/ld-linux-x86-64.so.2
lib:
	gcc -O2 -fPIC -shared winfb.c -o libwinfb.so -Wl,-soname,libwinfb.so -lX11
