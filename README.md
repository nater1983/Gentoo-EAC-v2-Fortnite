# Fortnite on Slackware (EAC Linux v2)

Step by step, for Slackware64-current (the development branch) with SysVinit and elogind.

This adds a second boot entry, **Slackware EAC**, to an existing Slackware. It starts the same system with the signed boot manager, kernel and NVIDIA modules that CachyOS publishes for Easy Anti-Cheat Linux v2. Your own kernel and boot loader are not changed. Nothing is spoofed or bypassed.

In this branch the scripts in `eac-boot/` are the Slackware version. `gui/` and `eac-boot/tests/` still expect the Gentoo names and do not work with these scripts yet.

# WARNING: SLACKWARE CAN DELETE THE MODULES OF THE EAC KERNEL

**Check one setting yourself. Our scripts do not do it for you.**

The EAC kernel is on the EFI partition and not in `/boot`. Slackware64-current has a clean-up, `remove-orphaned-modules` in the `mkinitrd` package, that deletes `/lib/modules/<version>` of the kernels it does not find. If it deletes the modules of the EAC kernel, NVIDIA's too, Fortnite no longer works. When it is switched on, it runs with `geninitrd`, for example when you upgrade your own kernel.

| `mkinitrd-1.4.11` | The clean-up |
|---|---|
| build 82 | **on** by default, looks only for `/boot/vmlinuz-<version>` |
| build 83 and newer | **off** by default, looks at every file in `/boot` and in `EXTRA_KERNEL_LOCATIONS` |

**Before you install the EAC kernel, and before you upgrade Slackware**, open `/etc/default/geninitrd` as root and set this. If the line is not there, or has a `#` in front, add it:

```sh
AUTO_REMOVE_ORPHANED_MODULES=false
```

- **Did you have build 82?** Your file may still say `true` after the upgrade to build 83. The new default is then only in `/etc/default/geninitrd.new`. Look at your own file.
- The modules of your own old kernels are then not removed either. Delete them yourself.
- **Before you run `remove-orphaned-modules` by hand**, run `remove-orphaned-modules --dry-run`. It only shows what it would remove. If the `-cachyos-eac` version is there, do not run it.
- **Do you want the clean-up on?** Only with build 83 or newer: tell it where the EAC kernel is, keep the EFI partition mounted, and check with `--dry-run` first. *Untested with the EAC kernel.* If your EFI partition is not on `/boot/efi`, change the path:

  ```sh
  EXTRA_KERNEL_LOCATIONS=/boot/efi/EFI/cachyos-eac
  ```

- **Already deleted?** As root, run `./install-eac-boot` in the folder `eac-boot`. It puts the modules back from `eac-boot/staging`. Then restart into Slackware EAC.

## What was tested

One machine, 2026-12-26 and 2026-12-27:

| Part | Used |
|---|---|
| Mini PC | AOOSTAR GEM10, AMI firmware |
| CPU | AMD Ryzen 7 6800H |
| Graphics | NVIDIA RTX 3090 Ti on OCuLink, plus the Radeon 680M in the CPU. Played with the monitor on the Radeon (HDMI) and on the RTX (DisplayPort) |
| System | Slackware64-current, kernel 7.3.11, elogind 257.16, dracut 113, cgroup v1, GRUB, Plasma on Wayland |
| EAC kernel | `linux-cachyos-eac` 7.4.0-5 |
| NVIDIA driver | 620.85.02 |
| Proton | GE-Proton11-14, the one Epic's launcher downloads. The game ran with DirectX 12 |

Result: `eac-check` had no failures with Secure Boot on, Epic's `verify-installation` returned 0, and Fortnite was played online on the RTX 3090 Ti, several matches with a normal return to the lobby.

Anything marked *untested* below was not run by us. Slackware 15.0 is untested. Epic does not list Slackware as supported and can change its requirements at any time.

## What you need

- 64-bit Slackware started in UEFI mode, with elogind.
- TPM 2.0 and the IOMMU switched on in the firmware.
- A firmware that can clear the Secure Boot keys ("Setup Mode").
- An EFI partition with 400 MB free, mounted at `/boot/efi`.
- From Slackware: `dracut`, `efibootmgr`, `libarchive` (bsdtar), `openssl`, `curl`, `python3`.
- From SlackBuilds.org: `sbsigntools` and `sbctl`. Two different packages, you need both. On -current, `google-go-lang` and `pcsc-lite`, which `sbctl` needs, are part of the system.

Before you start:

- If you use BitLocker or a LUKS volume bound to the TPM, have the recovery key ready. New Secure Boot keys change what the TPM measures.
- With Secure Boot on, your normal Slackware will not start, unless you sign its boot loader and kernel yourself.

### Check the machine

As root. These only read:

```sh
ls -d /sys/firmware/efi
cat /sys/class/tpm/tpm0/tpm_version_major
ls /sys/kernel/iommu_groups | wc -l
ls -l /lib64/libelogind.so.0
df -h /boot/efi
```

You want: the folder exists, `2`, a number above 0, the library exists, 400 MB free.

## Which CPU do you have?

The steps are the same. Only the firmware settings have other names.

| CPU | TPM setting | IOMMU setting | Status |
|---|---|---|---|
| AMD | fTPM | IOMMU or AMD-Vi (often also SVM) | tested |
| Intel | PTT | VT-d | *untested on Slackware*, the original project ran on an i9-14900K |

- `intel_iommu=on` is always written to the boot entry. It does nothing on AMD, so leave it there.
- AMD CPUs with built-in Radeon graphics: the kernel may leave that GPU outside the IOMMU. `eac-check` shows it as `[WARN]`, not `[FAIL]`. Fortnite ran here with that warning.
- Any other device that bypasses the IOMMU is still a `[FAIL]`.
- A special CPU level is not needed. The EAC kernel is a plain x86_64 package.

## Which graphics card do you have?

| Card | What to do | Status |
|---|---|---|
| NVIDIA GTX 16, RTX 20 or newer | Step 2: install exactly the driver version CachyOS built for | tested with RTX 3090 Ti |
| NVIDIA GTX 10 or older | Not possible with that card. CachyOS signs the open modules, which do not support it | not supported |
| AMD Radeon | Skip step 2. The driver is in the EAC kernel, Mesa comes from Slackware | *untested as the main card* |
| Intel | Skip step 2, same as AMD | *untested* |
| Two cards (hybrid, laptop, eGPU) | See "Two graphics cards" in step 8 | tested with Radeon + NVIDIA |

- The scripts look for `/usr/lib64/libnvidia-glcore.so.VERSION`. If it exists, they require the signed NVIDIA modules. If not, they leave NVIDIA out.
- An old NVIDIA card next to an AMD or Intel one: remove the NVIDIA driver, or `install-eac-boot` stops.
- There are reports of a black screen with kernel 7.4 and some Radeon cards, mostly on a Ryzen 5 4500: [CachyOS issue 1262](https://github.com/CachyOS/linux-cachyos/issues/1262). Step 5 shows whether you are affected, before you touch Secure Boot.

## Step 1: put UUIDs in /etc/fstab

With two NVMe disks the names `nvme0n1` and `nvme1n1` can swap between boots and between kernels. The start then stops at the check of the root file system with "Bad magic number in super-block". The disk is fine. Do not run the `e2fsck` that the screen suggests.

```sh
cp -a /etc/fstab /etc/fstab.bak
lsblk -o NAME,FSTYPE,UUID,MOUNTPOINT
```

In `/etc/fstab`, replace each `/dev/nvme...` or `/dev/sd...` with `UUID=...` from that list: root, swap, `/boot/efi` and any data partition. Then check it and restart once:

```sh
findmnt --verify
reboot
```

## Step 2: the NVIDIA driver (NVIDIA only)

The driver must be exactly the version CachyOS built its modules for. As your normal user, in the folder of this clone:

```sh
cd eac-boot
EAC_NVIDIA=yes ./fetch-cachyos-eac --list
```

Look at the line `NVIDIA driver it is built for`. On 2026-12-26 it was 620.85.02. `--list` downloads only the package lists.

We used NVIDIA's own installer with DKMS, which is part of Slackware64-current. It rebuilds the module when your own kernel is updated. Put your version in the first line:

```sh
V=620.85.02
wget https://download.nvidia.com/XFree86/Linux-x86_64/$V/NVIDIA-Linux-x86_64-$V.run
chmod +x NVIDIA-Linux-x86_64-$V.run
```

Close the desktop, log in as root on a console and run, in the folder of the download:

```sh
telinit 3
./NVIDIA-Linux-x86_64-*.run
```

| Question | Answer |
|---|---|
| Kernel module type | MIT/GPL (open) |
| DKMS | yes |
| 32-bit libraries | yes, if you have multilib |
| nvidia-xconfig | no |

Then:

```sh
dkms status
reboot
```

`dkms status` must say `installed` for your kernel before you restart. After the restart, `nvidia-smi` must show the new version.

Two rules from now on:

- Do not update the NVIDIA driver until CachyOS builds for a newer one.
- Never install headers for the CachyOS EAC kernel. Without headers DKMS skips it. With them it would build an unsigned module there, and that kernel refuses unsigned modules. `install-eac-boot` stops if it finds headers.

## Step 3: Epic's anti-cheat service

Epic's service expects systemd. `eac-sysvinit/` does that part on Slackware. As root, in the folder `eac-sysvinit`:

```sh
sh ./install.sh
mkdir -p /var/lib/eac-sysvinit
touch /var/lib/eac-sysvinit/enabled
/etc/rc.d/rc.eac start
/etc/rc.d/rc.eac status
```

You want `EAC socket adapter is running`. Then get Epic's setup program and run it. Replace `USERNAME` with the user who plays:

```sh
curl -fL -o easyanticheat_eos_setup https://modules-cdn.eac-prod.on.epicgames.com/service/linux_x64/easyanticheat_eos_setup
chmod +x easyanticheat_eos_setup
env PATH=/usr/local/libexec/eac-sysvinit/bin:$PATH LD_LIBRARY_PATH=/usr/local/libexec/eac-sysvinit/lib ./easyanticheat_eos_setup install standalone --uid=$(id -u USERNAME)
/usr/local/libexec/eac-sysvinit/eac-activate --check
```

As the user who plays, in the same folder:

```sh
env PATH=/usr/local/libexec/eac-sysvinit/bin:$PATH LD_LIBRARY_PATH=/usr/local/libexec/eac-sysvinit/lib ./easyanticheat_eos_setup verify-installation standalone; echo "exit code: $?"
```

You want `exit code: 0`.

### Start it at every boot

Add this to `/etc/rc.d/rc.local`:

```sh
case "$(uname -r)" in
  *-cachyos-eac)
    [ ! -x /etc/rc.d/rc.eac ] || [ ! -f /var/lib/eac-sysvinit/enabled ] || /etc/rc.d/rc.eac start
    ;;
esac
```

```sh
chmod +x /etc/rc.d/rc.local
```

It runs only on the EAC kernel, so nothing changes when you start your normal Slackware. There, start the adapter by hand if you need it: `/etc/rc.d/rc.eac start`.

Besides the service, `rc.eac start` sets up three things that the game needs and Slackware does not do at boot. An older `rc.local` block that does them itself can stay, but is no longer needed.

It mounts `securityfs`, which Slackware does not. The state of the kernel lockdown, the security modules and the TPM boot log are read from there. Without it `eac-check` reports two failures that are not real.

If the NVIDIA driver is installed, it loads `nvidia-uvm`, which nothing else loads at boot. Without it DirectX 12 could not start on our machine: the game fell back to DirectX 11 without saying so, and froze.

It raises `vm.max_map_count` if it is lower than 1048576. This limits how many memory areas one program can have. The kernel's default is 65530, and Proton asks for 1048576. With the default, Fortnite closed without any message almost every time we left a match for the lobby. With 1048576 it stopped. To see the value now: `cat /proc/sys/vm/max_map_count`.

## Step 4: download and install the EAC kernel

**First set `AUTO_REMOVE_ORPHANED_MODULES=false` in `/etc/default/geninitrd`**, see the warning at the top of this page.

Install `sbsigntools` from SlackBuilds.org. As your normal user, in the folder `eac-boot`:

```sh
./fetch-cachyos-eac
```

It downloads about 160 MB, checks checksums and signatures, and changes nothing on the system. Then as root, in the same folder (use `su`, not `su -l`, to stay in it):

```sh
./install-eac-boot --dry-run
```

Read what it would do. The `root=` in the boot entry must be your root partition. Then:

```sh
./install-eac-boot
./eac-entry add-to-order
./eac-entry show
```

You want `Slackware EAC is Boot....` and `It is in the boot order`. Your own boot loader stays first.

## Step 5: first start, Secure Boot still off

As root, in the folder `eac-boot`:

```sh
./eac-entry reboot
```

This starts the EAC kernel once. If the screen stays black or it hangs, hold the power button and switch it on again, and your normal Slackware starts.

In the new boot, as root in the folder `eac-boot`:

```sh
uname -r
./eac-check
```

`uname -r` must end in `-cachyos-eac`. With NVIDIA, `nvidia-smi` must work too. At this point only these are expected:

- `[FAIL] Secure Boot is disabled`
- `[FAIL] The firmware is in Setup Mode`, if the firmware has no keys
- `[SKIP]` or `[FAIL]` for the CachyOS EAC CA not being enrolled
- `[SKIP] Which certificate verified this boot`, without `tpm2-tools`
- `[WARN]` for an AMD GPU

Fix everything else before you go on.

## Step 6: the Secure Boot keys

Install `sbctl` from SlackBuilds.org. As root:

```sh
sbctl status
```

You want `Setup Mode: Enabled`. If it says `Disabled`, go to the firmware, clear the Secure Boot keys ("Reset to Setup Mode" or "Clear keys", often under Security, Secure Boot, Key Management), leave Secure Boot off, and come back.

```sh
ls -l /var/lib/sbctl/keys/custom/db/cachyos-eac-ca.der
sbctl create-keys
cp -a /var/lib/sbctl /root/sbctl-backup
sbctl enroll-keys --microsoft --firmware-builtin --custom
sbctl list-enrolled-keys
```

- **ASUS and Gigabyte boards:** leave out `--firmware-builtin`. CachyOS warns that it can cause a Secure Boot violation there.
- **"could not enroll built-in firmware keys":** run the command again without `--firmware-builtin`.
- **Keep `--microsoft`.** Graphics cards and other devices can carry firmware signed with those keys.
- **Never use `--yes-this-might-brick-my-machine`.**
- The files in `/root/sbctl-backup` are private keys. Do not share them.

The DB list must contain `CachyOS EAC CA`, Microsoft's certificates and `Database Key`. If `CachyOS EAC CA` is missing, stop.

Do not sign the files in `EFI/cachyos-eac` with `sbctl`. They must carry only the CachyOS signature.

## Step 7: Secure Boot on

Restart and enter the firmware.

1. Set Secure Boot to Enabled. If there is a mode, use Custom.
2. If it asks to install factory keys, answer No. "Standard" mode and "Restore factory keys" remove the keys from step 6.
3. Save and exit.

Some firmware switches Secure Boot on by itself as soon as the keys are enrolled. Ours did.

From now on the Secure Boot setting decides which system starts:

| Secure Boot | What happens | What starts |
|---|---|---|
| Enabled | The firmware refuses GRUB with "Invalid signature" or "Secure Boot violation". Press OK | Slackware EAC, for Fortnite |
| Disabled | GRUB starts as always | Normal Slackware |

The message is expected, because your own boot loader is not signed and stays first in the boot order. After OK our firmware went on to Slackware EAC by itself. If yours does not, choose Slackware EAC in its boot menu (on AMI: Save & Exit, Boot Override).

As root, in the folder `eac-boot`:

```sh
./eac-check
```

You want no `[FAIL]`. The `[SKIP]` for `tpm2-tools` and the `[WARN]` for an AMD GPU can stay.

**To change between the two:** switch only Secure Boot on or off in the firmware. The keys stay.

## Step 8: the launcher and Fortnite

In Slackware EAC, as your normal user:

1. Copy `fortnite.sh` from this folder to your Desktop:

   ```sh
   cp fortnite.sh "$(xdg-user-dir DESKTOP)"/
   chmod +x "$(xdg-user-dir DESKTOP)"/fortnite.sh
   ```

2. Double-click `fortnite.sh` on the Desktop. If the desktop asks, choose Execute. The first time it downloads the launcher to your Desktop, which shows no window until it is done.
3. Sign in, install Fortnite and start it. If the launcher offers to download its Proton runtime, accept.

From then on, `fortnite.sh` is all you need to play. **Keep the launcher on the Desktop**, the script looks for it only there. It uses the newest one it finds and makes it executable if needed. If the download fails, get the Linux AppImage from https://launcher.epicgames.com and put it there yourself.

### Two graphics cards

Without extra settings Fortnite ran on the Radeon in the CPU, not on the RTX 3090 Ti. When the NVIDIA driver is loaded, `fortnite.sh` sets these four variables, so that the game uses the NVIDIA card:

```sh
__NV_PRIME_RENDER_OFFLOAD=1
__VK_LAYER_NV_optimus=NVIDIA_only
DXVK_FILTER_DEVICE_NAME=NVIDIA
VKD3D_FILTER_DEVICE_NAME=NVIDIA
```

Check with `nvidia-smi` while the game runs: Fortnite must be in the list. In the game, NVIDIA DLSS and Reflex appear in the video settings.

- Close the game and the launcher completely before you start it in another way. A launcher that is still open keeps its old settings.
- For two cards without NVIDIA, for example an AMD CPU with a Radeon card, add these lines to `fortnite.sh` above the last line, with the name from `vulkaninfo --summary`. *Untested.*

  ```sh
  export DXVK_FILTER_DEVICE_NAME="part of the name"
  export VKD3D_FILTER_DEVICE_NAME="part of the name"
  ```

- If the monitor is connected to the slower card, every frame has to be copied back to it. Connecting it to the card that runs the game should be faster. *Untested.*
- With one graphics card there is nothing to do.

## Keeping it working

- **Your own kernel:** update it as usual, but first check `AUTO_REMOVE_ORPHANED_MODULES`, see the warning at the top. Otherwise the modules of the EAC kernel can be deleted.
- **NVIDIA driver and EAC kernel:** update them together, never one alone. `./fetch-cachyos-eac --list` shows what CachyOS offers and which driver it needs.
- **New EAC kernel:** install the matching NVIDIA driver, then repeat step 4 without `add-to-order`. The keys stay.
- **A firmware update** can remove the keys and the boot entry. Run `./install-eac-boot` and `./eac-entry add-to-order` again, then repeat step 6 without `create-keys`.
- **Keep the folder `eac-boot/staging`.** `./install-eac-boot` repairs the EAC boot from it.

## When something goes wrong

| What you see | What to do |
|---|---|
| `libsystemd.so.0` not found | `LD_LIBRARY_PATH` is missing in front of the command |
| "Unable to infer UID from pkexec/sudo" | Add `--uid=` as in step 3 |
| `verify-installation` exits with 9 | The adapter is not running: `/etc/rc.d/rc.eac start` |
| `verify-installation` exits with 22 | That user is not authorized. Run Epic's setup again with the right user |
| `eac-check`: lockdown and BPF LSM fail, "No such file" | `securityfs` is not mounted. Run `/etc/rc.d/rc.eac start` as root, see step 3 |
| Boot stops at the root file system check | Disk names swapped, see step 1 |
| `uname -r` shows your own kernel after `eac-entry reboot` | The firmware ignored it. Choose Slackware EAC in its boot menu |
| Slackware EAC is not in the firmware's boot menu | `./eac-entry add-to-order` |
| Fortnite freezes, "Application Hang Detected", `Xid 109` in `dmesg`, or the Rendering Mode always goes back to Performance | Look for `/dev/nvidia-uvm`. If it is missing, run `/etc/rc.d/rc.eac start` as root and start the game again, see step 3 |
| Fortnite closes without a message when you go from a match back to the lobby | `cat /proc/sys/vm/max_map_count` must show 1048576 or more. If it does not, run `/etc/rc.d/rc.eac start` as root and start the game again, see step 3 |
| `eac-check`: "The modules of the EAC kernel are missing", or the EAC kernel starts without NVIDIA or network | Slackware removed them, see the warning at the top. Run `./install-eac-boot` again |
| Nothing starts with Secure Boot on | Switch it off in the firmware |

The log of the anti-cheat service is `/var/log/easyanticheat_eos.log`.

## Removing it

*Untested.*

1. In the firmware, restore the factory keys and set Secure Boot as it was before.
2. As root, in the folder `eac-sysvinit`:

   ```sh
   env PATH=/usr/local/libexec/eac-sysvinit/bin:$PATH LD_LIBRARY_PATH=/usr/local/libexec/eac-sysvinit/lib /usr/local/bin/easyanticheat_eos uninstall standalone
   sh ./uninstall.sh
   ```

3. As root, in the folder `eac-boot`. `show` prints the number to use in place of `XXXX`:

   ```sh
   ./eac-entry show
   efibootmgr -b XXXX -B
   rm -r /boot/efi/EFI/cachyos-eac /boot/efi/loader/entries/slackware-eac.conf
   rm -r /lib/modules/*-cachyos-eac /usr/share/cachyos-eac /var/lib/eac-slackware
   ```

4. Remove the `case` block of step 3 from `/etc/rc.d/rc.local`.
5. If you want the clean-up of old modules, set `AUTO_REMOVE_ORPHANED_MODULES=true` in `/etc/default/geninitrd`. Remove the `EXTRA_KERNEL_LOCATIONS` line, if you added it for the EAC kernel.

## What changed for Slackware

`eac-sysvinit/`:

- Uses Slackware's `/lib64/libelogind.so.0` through a private link. The bundled `libsystemd.so.0.46.0` binary is gone. `install.sh` stops if elogind is missing, and replaces the library of an earlier install.
- `uninstall.sh` also removes the library.
- Waits 90 seconds for Epic's service to report ready, instead of 10.
- `rc.eac start` also mounts `securityfs`, loads `nvidia-uvm` and raises `vm.max_map_count`, see step 3.

`eac-boot/`:

- Modules go to `/lib/modules`.
- The NVIDIA version is read from the installed library, so it works with a package or with NVIDIA's installer.
- Tools in `/sbin` and `/usr/sbin` are found when run as a normal user.
- An AMD GPU that bypasses the IOMMU is a warning, not a failure.
- Stops if the EAC kernel has headers, because of DKMS.
- The parts for Gentoo's `eclean-kernel` are gone, including the kernel copy in `/boot`.
- Named "Slackware EAC", with its state in `/var/lib/eac-slackware`.

`fortnite.sh` is new. It starts the launcher from the Desktop, downloads it first if it is missing, and picks the NVIDIA card when there are two.

## Credits

- [firesand](https://github.com/firesand/Gentoo-EAC-v2-Fortnite), for the original project.
- [nater1983](https://github.com/nater1983/Gentoo-EAC-v2-Fortnite), for the SysVinit adapter.
- [rizitis](https://github.com/rizitis), for the Slackware port of the boot part and the testing.
- CachyOS, for the signed kernel, modules and boot manager, and [their guide](https://wiki.cachyos.org/configuration/easy_anti_cheat/).

---
If you prefer a portable version of Fortnite on an immutable Slackware USB stick or an external SSD drive, [slackware-atomic-eac](https://forge.slackware.nl/rizitis/slackware-atomic-eac) is what you need ;)