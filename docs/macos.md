# Macs

**Status: draft.** Two MacBook Airs are in Apple Business and neither has been
enrolled. The identity half is done; the baseline and the recovery-key escrow
are decided but not built. Each section says which it is.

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

    macs.<host> = { model; assignedTo; }

The person goes in `people` like anyone else. `admin` there means fleet
administrator — root on the NixOS laptops — and has no bearing on a Mac.

Serial numbers do not go in the inventory, for the same reason as everywhere
else (D13): this repository is public. Apple Business knows each Mac by its
serial, the inventory knows it by hostname, and the private asset register is
where the two are joined.

Nothing evaluates `macs`, so nothing checks it. An `assignedTo` that names
nobody is a typo that will sit there until someone reads it.

## Identity

**Done.** The domain is federated with Google Workspace and directory sync is
on, so a person's Managed Apple Account is their Google account: same address,
same password, same second factor. Creating or suspending someone in Google
Workspace is what creates or suspends them in Apple Business.

Two things this does not do:

- **The login password on the Mac is a separate, local password.** Suspending
  a Google account stops the person signing in to Apple services. It does not
  lock the laptop in their bag. That takes a lock or an erase from Apple
  Business — see offboarding below.
- **It does not cover personal Apple Accounts.** Once a domain is federated
  nobody can create a new personal Apple Account on it.

## Enrolling a Mac

**Not yet executed.** Expect corrections after the first one.

Both Macs were bought on the business account, so they appeared in Apple
Business on their own and belong to the organization from the first boot. A
Mac bought at retail, outside that account, has to be added by hand with Apple
Configurator on an iPhone, and then carries a 30-day window in which its user
can remove it from management.

1. Add the person to `people` and the Mac to `macs`, by pull request.
2. In Apple Business, check the Mac is assigned to the built-in device
   management service and that the baseline Blueprint is assigned to the
   person. **Do this before the Mac is first switched on.**
3. Hand over the Mac unopened, or erased. Enrolment happens in Setup
   Assistant, on a new or erased Mac. One that was set up before step 2 was
   done is not enrolled, and the way back is to erase it.
4. The person signs in with their Google account during setup.
5. Confirm in Apple Business that the Mac shows as enrolled and that FileVault
   is on, and record it in the asset register.

## The baseline

**Decided, not built.** One Blueprint, assigned to people rather than to
machines, making the same claims the NixOS baseline makes:

- FileVault on, with the recovery key escrowed.
- The screen locks when idle and needs a password to unlock.
- macOS updates are installed by a deadline rather than when convenient.
- The firewall is on.

Only the first of these has been checked against what the built-in service
actually offers. If it cannot enforce one of the others, that is a finding to
write down here, not something to leave implied.

The person is a local administrator of their own Mac (D43). So the baseline is
what the organization can enforce and see, not a limit on what its owner can
install — the same position `docs/software-policy.md` takes for engineers, for
the same reason.

## FileVault recovery keys

**Decided, not built.**

Apple Business holds each Mac's recovery key encrypted to a certificate the
organization uploads. It never shows a key: an Organization Administrator
downloads the encrypted key and decrypts it locally with the certificate's
private key.

That private key is to the Macs what the administrator age key is to the NixOS
laptops (D25): the one artifact held outside every system, which opens every
machine. It is kept the same way — offline, on removable media, never on a
laptop's disk — and it has the same property that losing it loses the keys.
Replacing the certificate does not re-encrypt keys escrowed under the old one.

The certificate must be uploaded **before** the first Mac is enrolled.

## Reassigning a Mac

1. Erase it — from the Mac, or from Apple Business. Not optional: the previous
   person's account and files are on it.
2. Pull request changing `assignedTo`, adding the new person to `people` if
   they are not there.
3. Enrol it as above. An erased Mac goes back through Setup Assistant and
   re-enrols on its own.

`mba-igor` is the first case: it is with oleg while this document is tested
and goes to its owner afterwards.

## Offboarding

`docs/access-control.md` has the full list; what differs for a Mac:

1. **Recover the device**, or failing that, lock or erase it from Apple
   Business. Unlike a NixOS laptop this is an act, not a request — it does not
   wait for the machine to pull anything. It does wait for the machine to be
   online.
2. **Suspend the Google account.** The Managed Apple Account signs in through
   it, so that stops both.
3. **Set `active = false`** in the inventory, by pull request, and keep the
   entry.
4. **Erase the returned Mac** before it goes to anyone else.

## Describing this accurately

Until the Blueprint exists and a Mac is enrolled under it, the accurate
statement about the Macs is that they are organization-owned, registered in
Apple Business, and that identity is federated. Encryption, screen locking and
patching are not yet enforced on them. Do not describe them as though they
are.

Nothing collects compliance evidence from either half of the fleet yet (D17).
Apple Business can show the state of a Mac; nobody has decided what is
reviewed, how often, or where the result is kept.

## Nix on a Mac

Not now (D43). It is possible — Nix installs on macOS, and nix-darwin would
give these machines a configuration in this flake — and it would deliver
tooling only. Nothing above could move to it: encryption, erase and enrolment
are things only device management can do on a Mac.
