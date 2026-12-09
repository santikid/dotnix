# dotnix

Personal Nix flake for macOS, NixOS, Linux containers, and an Apple Silicon NixOS host.

## Hosts

| Host | Platform | Role |
| --- | --- | --- |
| `santibook` | `aarch64-darwin` | macOS laptop |
| `opal` | `x86_64-linux` | NixOS host (Minisforum AI X1 Pro) |
| `jade` | `x86_64-linux` | Public VPS running ingress |
| `lime` | `x86_64-linux` | NixOS backup server |
| `ruby` | `x86_64-linux` | Incus VM |
| `santisasahi` | `aarch64-linux` | Apple Silicon NixOS laptop (Aurora Silicon stack) |

## Maintenance

```bash
make format
make check
make bootstrap
make rebuild
make update
make upgrade
make rekey
```

`make bootstrap` supplies the Opal and NixOS cache URLs and signing keys through `NIX_CONFIG`, replacing stale cache settings for that rebuild. Once that configuration is active, regular `make rebuild` invocations use the cache automatically.

## Installing On macOS

1. Install Xcode CLI tools.

   ```bash
   xcode-select --install
   ```

2. Install Nix using the Lix installer.

   ```bash
   curl -sSf -L https://install.lix.systems/lix | sh -s -- install
   ```

3. Clone this flake.

   ```bash
   git clone https://github.com/santikid/dotnix.git ~/.nix
   ```

4. Switch to the host configuration.

   ```bash
   nix run nix-darwin --extra-experimental-features "nix-command flakes" -- switch --flake ~/.nix#<host>
   ```

## Installing NixOS

Boot the NixOS minimal installer ISO, optionally load a keymap such as `loadkeys de`, then format and mount the disk:

```bash
parted /dev/sda -- mklabel gpt
parted /dev/sda -- mkpart primary 1MiB 512MiB
parted /dev/sda -- mkpart primary 512MiB 100%
parted /dev/sda -- name 1 EFI
parted /dev/sda -- name 2 root
parted /dev/sda -- set 1 boot on

mkfs.fat -F 32 /dev/sda1
mkfs.ext4 /dev/sda2

mount /dev/disk/by-partlabel/root /mnt
mkdir /mnt/boot
mount /dev/disk/by-partlabel/EFI /mnt/boot
```

For a new host, generate hardware config:

```bash
nixos-generate-config --root /mnt
```

Clone and install. When `opal` is reachable, supply the cache settings explicitly so the initial installation can reuse CI artifacts before the installed configuration takes effect:

```bash
git clone https://github.com/santikid/dotnix /mnt/.nix
nixos-install --flake /mnt/.nix#<machine> \
  --option extra-substituters http://opal:8180/dotnix \
  --option extra-trusted-public-keys 'dotnix:N7VDgNbJ+yj6YV97+97s5HrxQ38+27OSPm17BexG3qA='
```

## Installing NixOS on Apple Silicon

`santisasahi` runs the [Aurora Silicon](https://github.com/aurora-silicon/nixos-aurora) kernel, boot chain and Mesa on top of `nix-community/nixos-apple-silicon`, built against this flake's nixpkgs.

From macOS, run the Asahi Linux installer and pick "UEFI environment only". It creates the stub macOS, the EFI partition with this Mac's vendor firmware, and the first-stage boot loader. Then boot the `nixos-apple-silicon` installer image from USB. Create and mount the root subvolumes:

```bash
sgdisk /dev/nvme0n1 -n 0:0 -s
sgdisk /dev/nvme0n1 -p
mkfs.btrfs -L nixos /dev/nvme0n1p5

mount /dev/disk/by-label/nixos /mnt
btrfs subvolume create /mnt/root
btrfs subvolume create /mnt/nix
btrfs subvolume create /mnt/home
umount /mnt

mount -o subvol=root,compress=zstd,noatime /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/{nix,home,boot}
mount -o subvol=nix,compress=zstd,noatime /dev/disk/by-label/nixos /mnt/nix
mount -o subvol=home,compress=zstd,noatime /dev/disk/by-label/nixos /mnt/home

fatlabel /dev/disk/by-partuuid/`cat /proc/device-tree/chosen/asahi,efi-system-partition` EFI
mount /dev/disk/by-label/EFI /mnt/boot
```

Clone the flake to `/mnt/.nix` and install. Peripheral firmware is read from the EFI partition at boot, so the build is pure:

```bash
mkdir -p /mnt/tmp
TMPDIR=/mnt/tmp nixos-install --flake /mnt/.nix#santisasahi
```

The install writes GRUB and Aurora's second-stage loader (`m1n1/boot.bin`) to the EFI partition. The first stage stays the one the Asahi installer put there.
