# SHA-256 in RISC-V Assembly

SHA-256 hash written in RV32I assembly, run in [RARS](https://github.com/TheThirdOne/rars).

## Files

| File | Section | Owner |
|---|---|---|
| `main.s` | 1 Setup, 4 Repetition (loop over blocks) | TBD |
| `input.s` | 2 Input: read file, pad, load W0–W15 | TBD |
| `sha256_compress.s` | 3 SHA algorithm (compression) | (your name) |
| `output.s` | 5 Output: print H as hex | TBD |
| `test/test_abc.s` | Test for section 3 | (your name) |

## How to run

In RARS: **Settings → Assemble all files in directory** and
**Settings → Initialize program counter to global 'main' if defined**, then open `main.s`, assemble, run.

Command line:

```
java -jar rars1_6.jar sm main.s input.s sha256_compress.s output.s
```

## Contract between sections

`sha_block` (in `sha256_compress.s`) hashes one 64-byte block.

- **Before `call sha_block`:** the 16 message words are in
  `s0–s11, t3–t6` (W0 → s0 … W15 → t6), **already big-endian**
  (for "abc", s0 = `0x61626380`). Padding is done by `input.s`.
- **After it returns:** the 8 hash words are updated in memory at label `H`.
  Call it once per block; H carries over between blocks.
- It overwrites every register except `sp`, `gp`, `tp`.

## Test

Open only `test/test_abc.s` and `sha256_compress.s` in RARS and run.
Memory at `H` should read:

```
ba7816bf 8f01cfea 414140de 5dae2223 b00361a3 96177a9c b410ff61 f20015ad
```
