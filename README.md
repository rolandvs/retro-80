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


# tools

`bin2hex.py` - Utility to convert a `*.bin` file into Intel Hex format.

`fixlist.py` - Utility to reformat the output of `z80asm`


