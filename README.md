# msx-tools

## di
Fork of directory listing tool https://github.com/bladeba/MSX/blob/master/SRC/DI.v.011.asm by Victor Martinez.

Related files
* `di.asm` : source code
* `di.com` : resulting binary created by SjASMPlus

Changes:
* Compatibility fix for Nextor 3
* Reverse engineered the print speed improvements from v0.20
* Added `/W` switch for `dir/w` like output (dirs first and sorted alphabetically)
* Added `/d` for directories only
* Invert `/p` pause function, default off
* Display files with '$' in name correctly
* fixed showing longname of previous file if filename was only a truncated longname

## deltree
For recursively deleting files and directories.
Inspired by the old MS-DOS "delete tree" tool, asks for confirmation without `/Y`

Related files
* `deltree.asm` : source code
* `deltree.com` : resulting binary created by SjASMPlus
