# 8080 - 8085 - Z80

# z80asm

Z80ASM is only for Z80 mnemonics! To get `z80asm` for OSX use `brew install z80asm`.

```bash
$ z80asm --help

Usage: z80asm [options] [input files]

Possible options are:
-h      --help          Display this help text and exit.
-V      --version       Display version information and exit.
-v      --verbose       Be verbose.  Specify again to be more verbose.
-l      --list          Write a list file.
-L      --label         Write a label file.
-p      --label-prefix  prefix all labels with this prefix.
-i      --input         Specify an input file (-i may be omitted).
-o      --output        Specify the output file.
-I      --includepath   Add a directory to the include path.
Please send bug reports and feature requests to <shevek@fmf.nl>
```

```bash
$ blink z80asm -i blink.asm -o blink.bin --list=blink.lst --L=blink.map
$ python3 -m bin2hex blink.bin
```

## z88dk

The z88dk, has a prebuilt macOS download. The current release on SourceForge, v2.4, includes `z88dk-osx-2.4.zip` with binaries compiled for Intel and ARM Macs. Get it from `sourceforge.net/projects/z88dk/files/v2.4` or from [github](whttps://www.github.com/z88dk/z88dk/releases).

### Install

```bash
$ cd ~
$ unzip ~/Downloads/z88dk-osx-2.4.zip            # creates ~/z88dk
$ xattr -dr com.apple.quarantine ~/z88dk         # stop Gatekeeper blocking the binaries
$ echo 'export PATH="$HOME/z88dk/bin:$PATH"' >> ~/.zshrc
$ source ~/.zshrc
$ z88dk-z80asm -h                                # should print the help
```

The z88dk is a collection of assembler tools. It supports 8080, 8085 and Z80 opcodes.

```bash
$ z88dk-z80asm -m8085 -b -l -s usart.asm
$ python3 bin2ihex.py usart.bin > usart.hex
```

`-b` writes `usart.bin` and `-l` writes `usart.lis`. Using Z80-only instruction like `JR` or `DJNZ` generates an error.

If code is only assembly use `z88dk-z80asm` directly rather than via `zcc`. zcc is the C compiler front end, and it adds its own startup code and libraries. Watch the option spelling!

| option    | description    |
|----------|----------------|
| `-m8085` | Targets the 8085, described as "8085 with Zilog or Intel mnemonics." Z80-only instructions give an error!|
| `-b`     | Assembles and links to a binary named from the first object file's base name, with a `.bin` extension |
| `-l`     | Creates `file.lis` with source and object code|
| `-s`     | Symbol file, `usart.sym` (optional) |
| -oNAME`  | Optional: with `-b`, names the output binary FILE |
| `-m`     | Generate a map file called `file.map` |
| `-lFILE` | `FILE.lib` is added to the libraries searched |

To make things easier a `Makefile` was added:

```bash
$ make help

Usage: make [target] [VAR=value ...]

Targets:
  all          build src/NAME.asm (default)
  <name>       build src/<name>.asm, same as NAME=<name> (several allowed)
  clean        remove build/
  help         show this help

Variables (current value):
  NAME=uout_8085
               program to build: src/NAME.asm
  MODULES=
               extra modules from src/ to link, e.g. MODULES="io.asm util.asm"
  CPU=8085
               target CPU: 8085, 8080, z80, ...
  LOAD_ADDR=0000h
               load address for the .hex, must match ORG (use 4000h or 0x4000)
  V=1          show full commands (debugging)

Output in build/: NAME.bin  NAME.hex  NAME.lis  NAME.sym
  plus a line with size, SUM32 (byte sum) and CRC32 of the .bin

Changed CPU or LOAD_ADDR on the command line? Add -B to force a rebuild.

Examples:
  make zmon CPU=z80
  make NAME=zmon LOAD_ADDR=0x4000 -B
  make V=1 zmon

```

Example with the ZMON.asm:

```bash
$ make clean && make NAME=ZMON CPU=z80
  CLEAN build/
  ASM   ZMON.asm  (CPU z80)
  HEX   ZMON.hex  (load address 0000h)
  INFO  1507 bytes (05E3h)  SUM32 0002294Fh  CRC32 82426B2Ah
```

# tools

`bin2ihex.py` - Utility to convert a `*.bin` file into Intel Hex format.

`fixlist.py` - Utility to reformat the output of `z80asm`


