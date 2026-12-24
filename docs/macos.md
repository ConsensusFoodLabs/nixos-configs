# Macs

**Status: one Mac is set up, the administrator's own.** `mba-oleg` was
enrolled on 2026-12-24 and has its name, Nix and its configuration. FileVault
is on there, since a logout that afternoon; the rest of the baseline has not
been looked at on it.
`mba-igor` went through enrolment in December 2026 as a test and the baseline
was checked on it. On 2026-12-24 it was erased from Apple Business, so that
it can go to the person it is named for, and is having macOS reinstalled.
`mba-wan` is registered in Apple Business and has not been switched on. Two
things are still unproven: that an escrowed FileVault recovery key can
actually be decrypted, and that an ordinary person — not an administrator —
is sent through Google when they sign in. Each section says what has and has
not been seen to work.

## How a Mac is managed

Not from this repository. A Mac is managed by the device management service
built into Apple Business (business.apple.com), and this repository holds two
things about it: a line in `fleet/inventory.nix` saying who has it, and this
document (D43).

Nothing here is applied to a Mac. There is no `fleet-update` on one, no Nix,
and no configuration output. If a setting on a Mac needs to change, it changes
in Apple Business.

The business unit's laptops are Macs; engineering laptops are NixOS. The two
are held to the same policy by different machinery:

| | NixOS laptop | Mac |
| --- | --- | --- |
| Configuration lives in | this repository | a Blueprint in Apple Business |
| Reaches the machine by | the owner running `fleet-update` (pull) | Apple Business (push) |
| Disk encryption | LUKS (D4) | FileVault |
| Recovery key | per machine, in `fleet/secrets/` (D5, D24) | per machine, escrowed in Apple Business |
| Lost or returned laptop | recovery keyslot, then re-provision | remote lock or erase |
| Record of who holds it | `devices` in the inventory | `macs` in the inventory |

## What is in the inventory

    macs.<host> = { model; assignedTo; localUser ? assignedTo; }

The person goes in `people` like anyone else. `admin` there means fleet
administrator — root on the NixOS laptops — and has no bearing on a Mac.

Serial numbers do not go in the inventory, for the same reason as everywhere
else (D13): this repository is public. Apple Business knows each Mac by its
serial and the inventory knows it by hostname. The two are joined in
`fleet/secrets/<host>.yaml`, encrypted, because naming the Macs needs it
(D44).

`localUser` is the name of the account on the Mac, for a Mac where it is not
the person's inventory name. No Mac has one today. It matters only to the Nix
spike (below).

Each entry is evaluated as a nix-darwin configuration (D45), so an
`assignedTo` that names nobody fails `nix eval` of that Mac — when someone
runs it. Nothing runs it routinely.

## Identity

**Set up. The Google sign-in path has not been exercised on a Mac.**

The domain is federated with Google Workspace and directory sync is on, so a
person's Managed Apple Account is their Google account: same address, same
password, same second factor. Creating or suspending someone in Google
Workspace is what creates or suspends them in Apple Business.

Three things this does not do:

- **It does not apply to Organization Administrators.** Apple excludes that
  role from federated sign-in: an administrator's Managed Apple Account keeps
  its own Apple password and is asked for it directly, with no trip through
  Google. This is by design and not a fault in the federation. It is also why
  the first enrolment proved less than it appears to — it was done with an
  administrator's account, so nobody has yet signed in to a Mac through
  Google.
- **The login password on the Mac is a separate, local password.** Suspending
  a Google account stops the person signing in to Apple services. It does not
  lock the laptop in their bag. That takes a lock or an erase from Apple
  Business — see offboarding below.
- **It does not cover personal Apple Accounts.** Once a domain is federated
  nobody can create a new personal Apple Account on it.

**Not yet decided:** whether the Organization Administrator should be a
dedicated account rather than a person's everyday one, and who the second
administrator is. An administrator account has a password that Google cannot
reset, so the reasoning that puts a floor of two under the administrator age
key (D25) applies here unchanged.

## Enrolling a Mac

**Executed twice**, both times on `mba-igor` by an administrator: once out
of the box, and once on 2026-12-20 after erasing it.

Both Macs were bought on the business account, so they appeared in Apple
Business on their own and belong to the organization from the first boot. A
Mac bought at retail, outside that account, has to be added by hand with Apple
Configurator on an iPhone, and then carries a 30-day window in which its user
can remove it from management.

1. Add the person to `people` and the Mac to `macs`, by pull request.
2. For someone who is not an administrator, have them sign in at
   account.apple.com first and confirm they are sent to Google. Until this has
   been seen to work once, find out here and not at the handover.
3. In Apple Business, check the Mac is assigned to the built-in device
   management service. **Do this before the Mac is first switched on.** The
   baseline needs no step of its own: it is assigned to everyone (below).
4. Hand over the Mac unopened, or erased. Enrolment happens in Setup
   Assistant, on a new or erased Mac. One that was set up before step 3 was
   done is not enrolled, and the way back is to erase it.
5. The person joins a network by hand and signs in with their work account
   during setup.
6. Check the result on the Mac:

       profiles status -type enrollment
       fdesetup status
       /usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate

   Both enrolment lines should say yes, FileVault should be on, and the
   firewall enabled. Leave it idle and confirm it locks.

   FileVault may say Off at this point, with "deferred enablement" active
   for the account. Then log out and in again, and look once more. That is
   what the second enrolment took.
7. Record its serial and rebuild the names archive, so that it takes its
   inventory hostname (below).
8. Download and decrypt its recovery key (below), and record the Mac in the
   asset register.

## The baseline

**Built, and reported in effect on one Mac.** Apple Business did not report
it so at first, and an earlier version of this page claimed more than had
been checked; both are described below.

One Blueprint, assigned to the **All Users** group, so that it applies to a
new person without anyone remembering to add them. It carries four
configurations making four claims:

| Claim | Configuration |
| --- | --- |
| The disk is encrypted | FileVault |
| The screen locks when idle and needs a password | Password and Screen Unlock |
| macOS updates install by a deadline | Software Update |
| The firewall is on | Application Layer Firewall |

Where each stood on `mba-igor`, the first Mac to be enrolled:

- **Screen lock and update deadline: in effect.** The lock was seen on the
  Mac. Apple Business showed macOS 27.2.1 pending with an enforcement date,
  and the Mac is now on 27.2.1, ahead of that date.
- **FileVault: on, after a logout.** After the second enrolment, on
  2026-12-20, `fdesetup status` said Off, with "deferred enablement" active
  for the account: the configuration had arrived, and encryption was
  waiting for the person's next logout or login. It stayed that way for as
  long as they stayed logged in, through the whole of the Nix install
  below. After logging out
  and in again `fdesetup status` says On. So a Mac that is enrolled and in
  use is not encrypted until that happens, and nothing makes it happen.
  What Apple Business reports for it now has not been looked at. The first
  time round FileVault was already On when first checked. The screen lock
  and update deadline above were seen before the erase, and have not been
  looked at since.
- **Firewall: on.** Apple Business reported it On before the erase, and
  after the second enrolment `socketfilterfw --getglobalstate` on the Mac
  says enabled.

On `mba-oleg`, enrolled on 2026-12-24, one of these has been looked at.
`fdesetup status` said Off with "deferred enablement" active for the
account, more than two hours after the Mac was set up: the same wait for a logout,
on a Mac that was in use and had not had one. After its person logged out
and in, within the half hour, it said On, with a personal recovery key and
no institutional one. Whether Apple Business holds that key has not been
looked at.

**Apple Business reported FileVault and the firewall as Off at first**, and
listed the Mac under "FileVault Turned Off" and "Firewall Turned Off", while
both configurations were assigned, the Mac had been seen minutes earlier, and
`fdesetup status` on it said On. A reboot and a recovery key rotation did
not change it. Some time later, without any change to the Blueprint, both
read On. In between, the Mac installed macOS 27.2.1 and restarted. Whether it
was the update, the passage of time, or something else is not known.

What to take from that when enrolling the next Mac: Apple Business's status
for a new Mac can be wrong for a while, in the direction of understating.
Check on the Mac (step 6 of enrolling), and look at Apple Business again a
day later before treating an Off as a fault. Apple Business shows what is
*assigned* to a Mac and nowhere shows what is *installed*, so it cannot be
used to tell the two cases apart.

An earlier version of this page said all four claims had been seen in effect
on `mba-igor`. That was written from a general "all looks good", when only
the screen lock and the update deadline had been checked.

The values — how many idle minutes, how many days before an update is forced
— are in Apple Business and deliberately not copied here. A number written in
two places is true in one of them.

Things worth knowing about it:

- **"All Users" means every Apple device a person enrols**, not only the Macs
  the organization bought. If someone enrols their own iPhone or Mac with
  their work account, the Blueprint follows them there. How much of the
  baseline reaches a personally enrolled device has not been looked at;
  Apple's guide says the firewall configuration, at least, does not.
- **There is no Wi-Fi in it, on purpose.** A Mac has to be online to enrol, so
  a Wi-Fi configuration cannot help the first boot, and afterwards people add
  their own networks. It would also put a shared password in Apple Business
  and on every Mac.
- **The Blueprint could not be created without one.** With the "Blueprints for
  user devices" template, the button to create the Blueprint stayed inactive
  until a Wi-Fi network was filled in. It was created with one and the Wi-Fi
  configuration was then removed by editing the Blueprint. If a second
  Blueprint is ever needed, expect the same.
- **A second Blueprint will conflict with this one** for anyone who is in
  both, and Apple Business will ask which takes priority.

The person is a local administrator of their own Mac (D43) — Setup Assistant
creates the account that way. So the baseline is what the organization can
enforce and see, not a limit on what its owner can install — the same position
`docs/software-policy.md` takes for engineers, for the same reason.

## FileVault recovery keys

**No escrow has ever been confirmed, and no Mac is encrypted today.**
`mba-igor` was erased on 2026-12-20 and encrypted again the same day
(above), which gave it a new recovery key and voided the one before. On
2026-12-24 Apple Business showed FileVault as On for it and offered that key
to download. Nobody downloaded it, and the erase sent the same day voids it
too. The test waits for the next Mac to be enrolled.

Before the erase: while Apple Business was reporting FileVault as Off for
`mba-igor` it held no recovery key for it and offered none to download;
rotating the key on the Mac did not change that. Once it reported FileVault
as On it offered a key to download, and nobody downloaded or decrypted one
before the Mac was erased. `/var/db/FileVaultPRK.dat` was present on the
Mac, which is where macOS writes the recovery key encrypted to the
organization's certificate, so the escrow setting did reach it. Until a key
has been downloaded and decrypted, treat the Macs as having no recovery path
— an escrow nobody has opened is a belief, not a control.

Apple Business holds each Mac's recovery key encrypted to a certificate the
organization uploads: PEM, with an RSA key of at least 2048 bits. It never
shows a key. An Organization Administrator downloads the encrypted key and
decrypts it locally with the certificate's private key.

That private key is to the Macs what the administrator age key is to the NixOS
laptops (D25): the one artifact held outside every system, which opens every
machine. It is kept the same way — offline, on removable media, never on a
laptop's disk — and it has the same property that losing it loses the keys.
Replacing the certificate does not re-encrypt keys escrowed under the old one.

To read a Mac's recovery key:

1. Devices > Inventory > the Mac > FileVault > **Download Key**. This gives
   `FileVaultRecoveryKeysEncrypted.csv`.
2. Copy that Mac's "Encrypted Recovery Key" cell into a file, and with the
   private key to hand:

       base64 -d key.txt | openssl smime -decrypt -inform der -inkey <private-key>.pem

If Apple Business shows no key for a Mac — which is what happens when the Mac
was encrypted before the FileVault configuration reached it — rotate it on the
Mac and look again:

    sudo fdesetup changerecovery -personal

That is also how a key is rotated after it has been used or read.

## Hostnames

**Working on two Macs.** The archive was built, uploaded, and `mba-igor` took
its name from it. The archive was replaced once, on 2026-12-24, to add
`mba-oleg`, and `mba-oleg`, enrolled later that day, took its name from the
new one. `mba-wan` is in the table and has not been enrolled. What a Mac that
was already enrolled does with a replaced archive is still unseen, since none
was enrolled when it changed.

macOS names a Mac after whoever set it up — `Olegs-MacBook-Air` — and Apple
Business has no setting for the name. A script does it instead (D44): Apple
Business delivers it as a Managed Background Task, it reads the Mac's serial,
finds that serial in a table, and sets the name the inventory gives it.
launchd runs it again, so a name changed by hand is put back.

For a new Mac, after it is in `macs`:

    nix run .#fleet-macnames -- add <hostname>     # asks for the serial
    # commit fleet/secrets/<hostname>.yaml, open a PR

    nix run .#fleet-macnames -- build              # needs .admin-key
    # upload result-macnames.zip to Apple Business

In Apple Business: Devices > Configurations > Managed Background Tasks.
Upload the archive, give `fleet-macname` as the executable path, run it as a
**system daemon**, on load and on an interval, and put the configuration in
the baseline Blueprint. Replacing the archive later is the same screen.

`build` prints a checksum. The same serials give the same bytes, so a
checksum that has not changed means there is nothing new to upload.

Seen to work, with a throwaway script that only wrote `id` to a log file:

- a system daemon delivered this way runs as root (`uid=0`);
- the executable path is the file's name at the top level of the archive.

Not known yet:

- whether replacing the archive re-runs the task on Macs that already have
  it;
- how often "on an interval" really is, and so how long a name changed by
  hand survives.

Anything new delivered this way should go out first as something that cannot
do harm. It runs as root on every Mac the Blueprint reaches.

The name is enforced only as far as the script keeps running. The person is a
local administrator; they can rename the Mac and it will be renamed back, and
whether they can stop the task has not been looked at. Apple Business
identifies a Mac by its serial regardless, so nothing depends on the name
being right.

A Mac the table does not know — one enrolled before the archive was rebuilt,
or someone's own device under the same Blueprint — is left alone.

## Reassigning a Mac

**Erasing and enrolling again has been done once; handing over has not.**
On 2026-12-20 `mba-igor` was erased from the Mac itself (Erase All Content
and Settings) and set up again by the same person. It enrolled on its own,
took its name back, and got Nix and its configuration with nobody typing a
command (below). The firewall came back by itself; FileVault came back
only after a logout (the baseline).
No Mac has gone from one person to another, and lock from Apple Business
has not been used.

**Erase from Apple Business has been used once, and it cost a reinstall of
macOS.** On 2026-12-24 it was chosen for `mba-igor` (Devices > Inventory >
the Mac > More > Erase). Apple Business had last seen the Mac that morning,
and straight away showed "Device was erased". The confirmation had said the
Mac tries to erase its contents and settings, and that if that fails it is
erased fully and needs macOS reinstalled. The second is what happened: the
Mac was found in Recovery, at the window that offers Reinstall macOS, and
the reinstall was started from there. Why the lighter erase failed is not
known. Whether the reinstall finishes and the Mac enrols afterwards has not
been seen yet.

So the two ways to erase are not equal. From the Mac (Erase All Content and
Settings) it was back at Setup Assistant by itself. From Apple Business it
needed someone at the Mac, a network and a long download before it could be
handed to anyone. Prefer the Mac's own erase when the Mac is to hand, and
keep the one from Apple Business for a Mac that is not.

The device's page in Apple Business afterwards holds a PIN "to unlock the
device and reinstall macOS", although the confirmation had said none would
be needed. Whether the Mac asks for it anywhere was not noted.

1. Erase it — from the Mac, or from Apple Business. Not optional: the previous
   person's account and files are on it.
2. Pull request changing `assignedTo`, adding the new person to `people` if
   they are not there. The hostname and the serial stay as they are, so the
   names archive does not change.
3. Enrol it as above. An erased Mac goes back through Setup Assistant and
   re-enrols on its own.

`mba-igor` is the first case. It was with oleg while this document was
tested. On 2026-12-24 it was erased and the inventory changed; once macOS
is back on it, setting it up is Igor's to do, with an account named `igor`.

## Offboarding

**Not yet executed.** `docs/access-control.md` has the full list; what differs
for a Mac:

1. **Recover the device**, or failing that, lock or erase it from Apple
   Business. Unlike a NixOS laptop this is an act, not a request — it does not
   wait for the machine to pull anything. It does wait for the machine to be
   online.
2. **Suspend the Google account.** The Managed Apple Account signs in through
   it, so that stops both. An Organization Administrator is the exception
   again: their Apple account has its own password and is removed in Apple
   Business.
3. **Set `active = false`** in the inventory, by pull request, and keep the
   entry.
4. **Erase the returned Mac** before it goes to anyone else.

## Describing this accurately

What can be said today: the three Macs are organization-owned and registered
in Apple Business. Two have been enrolled. On the first, while it was, disk
encryption, screen locking, the firewall and update deadlines were set by a
baseline that applies to every person by default, and Apple Business
reported each as in effect; it has since been erased for its next holder.
The second, `mba-oleg`, is in use by an administrator. Its disk is
encrypted, which the Mac itself was asked and Apple Business was not, and
nobody has looked at the rest of the baseline on it.

What cannot: that the organization can recover an encrypted Mac — no recovery
key has been downloaded and decrypted — or that remote lock works, since it
has not been used. Remote erase has been used once: the Mac was left in
Recovery, needing macOS reinstalled. That nothing of its contents survived
was not checked separately. `mba-wan` is not enrolled and none of this is
true of it yet.

Nothing collects compliance evidence from either half of the fleet (D17).
Apple Business can show the state of a Mac; nobody has decided what is
reviewed, how often, or where the result is kept.

## Nix on a Mac

**A spike, seen on `mba-igor` and `mba-oleg` (D45).** Not decided for the
Macs in general (D43). It is not part of enrolment for everyone: a Mac gets
Nix when its person is assigned the Blueprint that carries the install task
(below). On 2026-12-24 that Blueprint had two people in it, oleg and Igor.
`mba-oleg` took Nix that day, `mba-igor` takes it when it is set up again,
and `mba-wan` does not.

What it is: every entry in `macs` is also a `darwinConfiguration` in this
flake, built by nix-darwin from `modules/darwin`. It carries the same shared
home-manager layer as the NixOS laptops, with the person's identity from the
inventory, and a `fleet-update` command. It delivers tooling only. Nothing
above can move to it: encryption, the screen lock, erase and enrolment are
things only device management can do on a Mac, and they have to hold on a Mac
where Nix was never installed or has been removed.

A configuration existing in the flake puts nothing on a Mac. It reaches one
when someone installs Nix there and applies it, as below.

**Applied once, on `mba-igor`, on 2026-12-19.** With Determinate Nix 3.25.0
on macOS 27.2.1 the configuration built and switched, and in a new terminal
the shared tools, `fleet-update` and the person's git identity were all
there. After the configuration was merged, `fleet-update` on the Mac fetched
`main` and switched to it, and later delivered a real change: a fix to the
shell setup, written and evaluated on Linux, first built on the Mac, and
seen working there. That is one Mac, one day. Not yet seen: a macOS update
with Nix installed.

The administrator workstation is Linux: it can evaluate a Mac's
configuration and cannot build it. So a change to `modules/darwin` is first
built on a Mac, by whoever applies it.

**Which Nix.** Determinate Nix, not upstream. The reason is delivery and
nothing else: Apple Business pushes signed installer packages, upstream Nix
publishes an install script, and Determinate Systems publishes a signed
package of its own build of Nix. That build is based on upstream releases
and its vendor describes it as fully compatible with them; whether this
flake builds under it is part of what is being tried. What comes with it:

- It runs its own daemon and owns `/etc/nix/nix.conf`, so the configuration
  sets `nix.enable = false` and no `nix.*` option can be set from here.
- It sends telemetry to its vendor by default — operating system and
  hardware properties, language and timezone, by the vendor's account. It
  can be turned off. Nothing here turns it off yet.
- It is upgraded by `sudo determinate-nixd upgrade` or by installing a newer
  package, not by anything in this repository.

To put it on a Mac:

1. Install Determinate Nix. Either by hand: download the package for a
   specific release from the vendor and open it. It is signed by Apple
   Developer team `X3JQ4VPJZ6`.

   Or from Apple Business, with nobody at the keyboard. **This has worked
   once**, on `mba-igor` on 2026-12-20: with Nix removed from the Mac and
   the two configurations below assigned, `nix --version` answered
   afterwards and nobody had run an installer. It is not part of enrolment
   and no other Mac has it.

   - `fleet-nix-install`, a Managed Background Task: a zip holding
     `scripts/macos/fleet-nix-install` alone, executable path
     `/fleet-nix-install`, task identifier
     `com.consensusfoods.fleet-nix-install`, run as a system daemon on a
     time interval of 15 minutes. The script downloads Determinate's signed
     package for the release pinned in it, refuses it unless its SHA-256 is
     the one pinned beside it, unpacks the installer to
     `/var/db/fleet-nix-install` and runs it there. Apple Business refuses
     an archive large enough to carry the installer itself.
   - `nix-installer-full-disk-access`, a custom configuration:
     `scripts/macos/nix-installer-full-disk-access.mobileconfig`. It grants
     Full Disk Access to a binary at that one path carrying Determinate's
     signature, and to nothing else. Full Disk Access is every user's mail,
     messages and files; the grant stays on the Mac for as long as the
     configuration is assigned.

   Both are in a Blueprint of their own, assigned to the person (see below
   for why not to the Mac). The script installs nothing without the profile,
   does nothing on a Mac that already has Nix, and after one failed install
   stops until `/var/db/fleet-nix-install-failed` is removed. It logs to
   `/var/log/fleet-nix-install.log`.

   On a Mac whose Nix it installed, the same script then does step 2 below,
   once. **This has worked once**, on `mba-igor` on 2026-12-20, at the
   second attempt and on a Mac that had been switched before. The first
   attempt built the configuration unattended and then had the switch
   refused creating `/etc/pam.d/sudo_local`: "Operation not permitted", the
   guard that stopped the installer at `/etc/fstab`, met this time by a
   program out of the Nix store, which no profile can name. So the
   configuration now writes nothing under `/etc/pam.d` or `/etc/sudoers.d`
   (`modules/darwin`), and with that the second attempt ran to the end. A
   setting added later that writes to a guarded path would break it again,
   and only for Macs set up this way.

   **And once from nothing**, the same day: `mba-igor` was erased, enrolled
   again, and left alone with its person logged in. The log ended at
   "applied", and `nix` and `jj` answered in a new terminal. Neither stage
   can have failed on the way, since one failure stops the script; how many
   times it waited and tried again is not recorded, the log having been
   read only for its last line.

   **And on a second Mac**, `mba-oleg`, on 2026-12-24, on macOS 27.3, read
   from its log. The log opens at 13:44:11 UTC and has Nix installed 27
   seconds later. The first switch failed at 13:45:21, on the `admin`
   account (see Reaching a Mac as an administrator). With the configuration
   changed and `/var/db/fleet-nix-apply-failed` removed, the run at 14:38:33
   built it and switched, and the log ends at "applied" seven seconds on.

   It builds and activates whatever `main` holds for the Mac at that moment,
   as root, with nobody watching. It waits, trying again every interval,
   until the Mac carries its inventory name, the account the configuration
   is written for exists, and that person is logged in. If the switch
   refuses to replace files in `/etc`, it renames the ones named, as a
   person is told to, and tries once more. After one failed switch it stops
   until `/var/db/fleet-nix-apply-failed` is removed. It never applies a
   second time: following `main` afterwards is `fleet-update`, run by the
   person.

   What is not known: whether the install works with nobody logged in,
   whether it works on a Mac other than this one, and what a new release of
   the installer or of macOS does to it.
   Moving to a new release means changing the version and hash in the
   script and uploading the archive again.

   **Pushing the package itself from Apple Business does not work.** What
   was done: the package was added under Devices > macOS Packages with its
   address and SHA-256, and put in a Blueprint of its own — not the baseline
   Blueprint, which goes to everyone — assigned to the *person*. A Mac that
   someone has signed in to cannot be given a Blueprint directly; only a Mac
   with no user can, and the Blueprint follows the person instead.

   What happened: Apple Business delivered it within minutes and macOS ran
   the installer, as root, with nobody at the keyboard. The installer then
   failed replacing `/etc/fstab` with "Operation not permitted", and was not
   retried.

   Why, from the Mac's privacy log at the moment of a second failure:
   `/etc/fstab` is a file macOS protects with its privacy controls, so that
   root is not enough to write it. When the installer tried, macOS asked two
   questions about it and got no for both.

   - Does it have Full Disk Access? The program judged was the installer
     binary itself, `nix-installer`, running as a "background session":
     root, with no logged-in user behind it. Nothing grants it that, so:
     denied.
   - Does it have the narrower permission to administer system files? That
     question is answered by a per-user service, and for a process with no
     user there is none to ask. The request fails, which counts as denied.

   Opened by hand, the same package is run on behalf of the person at the
   keyboard, and is allowed. `/var/log/install.log` shows that difference in
   its "Set responsibility to pid" line: `Installer.app` by hand,
   `appstored` — the daemon that installs for device management — when
   pushed.

   What was tried to get round it: a privacy profile granting Full Disk
   Access to `appstored`, uploaded to Apple Business as a custom
   configuration. Apple Business delivered it and macOS installed it, and
   the install failed exactly as before, because `appstored` is not the
   program macOS judges. The profile has been withdrawn.

   What makes this hard: a privacy grant names a command-line program by
   its path, and the package runs `nix-installer` from a temporary folder
   whose name is different on every install. So there is no path to name.
   The vendor's own guide has a person run the install from a self-service
   portal, which sidesteps all of this by having a user present.

   Changing installer does not help. As of December 2026 every one of them
   writes `/etc/fstab` with no option not to: the upstream shell script, the
   upstream Rust installer, Determinate's, Lix's and Flox's, each read in
   source or in the shipped package. Upstream publishes no macOS package,
   and its installer binary is not signed by a developer identity, so it
   could not be named in a privacy grant either. Determinate's is, which is
   the remaining reason to prefer it.

   What got round it is the pair of configurations above: the same signed
   `nix-installer`, put at a path that does not change, so that a profile
   can name it.

   Two things to know about that failure. It leaves pieces behind — a "Nix
   Store" volume, `/etc/nix`, an entry in `/etc/synthetic.conf` — and its
   error handler files a bug report with the vendor, attaching files named
   for the Mac's serial number and hostname.

   Apple Business's package feature is also made for applications: it asks
   for the bundle ID of the app a package installs, to report whether it is
   installed. This package installs no app, so there is no right answer and
   the reported status means nothing.
2. Build the Mac's system and switch to it. Where Apple Business installed
   Nix the task is meant to do this by itself, as above. By hand, in a
   terminal on the Mac: `<ref>` is
   `github:ConsensusFoodLabs/nixos-configs`, with `/<branch>` appended to try
   a branch:

       nix build '<ref>#darwinConfigurations.<hostname>.system'
       sudo ./result/sw/bin/darwin-rebuild switch --flake '<ref>#<hostname>'

   If the first switch refuses to overwrite files already in `/etc`, it says
   which to rename; rename them and run it again.
3. Open a new terminal. `fleet-update` is now a command, and from here on it
   is how the Mac follows `main`, as on the NixOS laptops. It asks for the
   person's password, since they are an administrator of their own Mac.

**The account name.** The configuration is written for one account, and takes
its name from `assignedTo`: a Mac assigned to `wan` expects `/Users/wan`.
macOS asks the person to choose that name in Setup Assistant, and nothing
here can create or rename the account. So a Mac that is to take Nix has its
account created with the person's inventory name. `mba-igor`'s first one
was not — it was `mingaleg`, while the Mac was assigned to `oleg` — which is
what `localUser` in the inventory is for. It is an exception to carry, not a
second way of doing it, and no Mac carries it now.

To take it off again: `sudo darwin-uninstaller`, then
`sudo /nix/nix-installer uninstall`. The shell files home-manager put in the
home directory are left pointing at a store that is gone, until a
configuration is applied again or they are deleted. If Apple Business
installed Nix, `/var/db/fleet-nix-installed` and `/var/db/fleet-nix-applied`
remain and stop it doing either again; remove both, and Nix and the
configuration come back within the interval for as long as the two
configurations are assigned. Erasing the Mac, which
is how one changes hands anyway, removes all of it.

## Reaching a Mac as an administrator

**Executed on two Macs**, from `x1c-oleg` on the same network: on `mba-igor`
on 2026-12-20 and on `mba-oleg` on 2026-12-24 the key opened `admin`, and
`sudo` there was root without a password. Both times that was after a
`fleet-update` at the Mac. The unattended first switch met the account on
`mba-oleg` and was stopped by it; the configuration was changed for that,
and the changed one has run there, unattended and then not (below).

A Mac with its configuration applied (above) has an `admin` account that the
SSH keys of every active administrator in the inventory open (D46). It is the
Mac half of the one on the NixOS laptops (D32), and the keys are the same
list. From a machine on the same network:

    ssh -i <private key> admin@<hostname>.local

What it is:

- **A hidden account with no password.** It does not appear at the login
  window and cannot be logged into there, or with `su`. The only way in is
  an administrator's key.
- **Root.** `sudo` as `admin` asks for nothing, so the key is root on the
  Mac, as it is on a NixOS laptop.
- **The only account SSH accepts.** Remote Login is switched on for the Mac,
  with passwords refused and no account but `admin` allowed. A person cannot
  SSH into their own Mac, with a password or a key of their own.
- **There only while the configuration is.** A Mac with no Nix, or one that
  has not yet applied its configuration, has no such account and cannot be
  reached this way. Lock and erase from Apple Business do not depend on it.

What it costs is what D32 says of the NixOS laptops: a listening service on
a laptop that travels, bounded by there being no password to guess; and one
key file that is root on every machine.

What the administrator sees there is everything. Root on someone's Mac reads
their files, and macOS's privacy prompts are the only thing in the way of
some of them over SSH. This is the same position as on a NixOS laptop, and
it is new for the people with Macs.

What was seen on `mba-igor`:

- The firewall the baseline turns on lets SSH in.
- `fleet-update`, typed in a terminal, created the account with no password
  (`Password: *`, no `AuthenticationAuthority`) and wrote its sudo rule in
  `/etc/sudoers.d`, which macOS guards against a switch nobody started (see
  the first switch, above).
- A key opens an account that has no password, and `su admin` at the Mac
  refuses an empty one.
- **macOS has a list of its own for Remote Login.** The group
  `com.apple.access_ssh` exists on a Mac out of the box and holds the
  Administrators group; anyone outside it has their key accepted and the
  connection closed, with nothing said. The first attempt met exactly that.
  The configuration now adds `admin` to that group, and to no other: it is
  not a macOS administrator.

What the unattended first switch did with it, on `mba-oleg` on 2026-12-24:
it failed. macOS does not let a switch that nobody started create an
account. nix-darwin tests for that before it changes anything, and when the
test fails outside a person's session it aborts the whole switch ("users
cannot be created over SSH without Full Disk Access", although no SSH was
involved). The Mac was left with Nix and no configuration, and the install
task stopped, as it does after any failed switch.

So nix-darwin is no longer told about the account. The configuration makes
it in its own step at the end of a switch, asks the same question first, and
when the answer is no says so and goes on. A Mac set up unattended therefore
has no `admin` account until its person first types `fleet-update`, and
cannot be reached this way before that.

What that did on `mba-oleg`, the same day, read over SSH afterwards:

- The unattended switch ran to the end. It made the SSH host keys on its
  way, was refused the account, said so in the log in the module's words,
  and the log ends at "applied".
- The account was made nineteen seconds after that, by `sysadminctl` with a
  `sudo` running beside it in the Mac's system log, which is what a
  `fleet-update` in a terminal looks like. What that `fleet-update` printed
  was not kept. The account has the right uid, is hidden, and is in
  `com.apple.access_ssh` and in no administrators group; the sudo rule was
  written within the minute.
- The key then opened `admin` from `x1c-oleg`, and `sudo` was root.

What is not known:

- Whether the unattended switch alone turns Remote Login on. It was first
  tried after the `fleet-update`, so either may have done it.
- That the account on `mba-oleg` refuses a password at the Mac. `su admin`
  was tried on `mba-igor` only.
- Whether macOS's own updates leave Remote Login on.

To check it on a Mac, after `fleet-update` there and from another machine:

    ssh -i <private key> admin@<hostname>.local 'id; sudo -n true && echo root'

and on the Mac itself, that the account takes no password: `su admin`, with
an empty password and with a wrong one, should both be refused.

Removing an administrator's key from the inventory closes a Mac to them only
when that Mac next runs `fleet-update`, as on the NixOS laptops.
