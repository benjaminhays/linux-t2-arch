linux-t2
========

Arch Linux package for Linux kernel with bleeding edge T2 Mac support.

Political messages have been removed from the kernel localversion variable, but the rest of the code is preserved.

To build yourself:

```sh
git clone https://github.com/benjaminhays/linux-t2-arch
cd linux-t2-arch
makepkg -si
```

Or you can `sudo pacman -U` the packages Github CI builds, which can be found on the releases page, or nothing if you have followed T2Linux guide properly, even better!
