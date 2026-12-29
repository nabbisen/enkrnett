# The front page of the store repository

**Entry point.** [The folder's README](../README.md) ·
**Belongs to.** [implementation-handoff.md](./implementation-handoff.md), the hand-over between
steps 2a and 3.

The input store's first public place is a repository of its own. What follows below the line is
the text of that repository's `README.md`. The repository holds that file and nothing else in its
tree: the store is in its releases.

Settings of the repository, for whoever creates it:

| Setting | Value | Why |
|---|---|---|
| Visibility | Public | ENK-BUILD-013 |
| Immutable releases | On, before the first release is published | Assets and tags cannot be changed afterwards |
| Issues, wiki, discussions, projects | Off | Questions belong in the project's repository; one place |
| Description | "Input store of Enkrnett: the exact OpenWrt files its builds read. Not a release, not a package feed." | Read before anything else |

---

# Enkrnett input store

This repository holds the exact files of [OpenWrt](https://openwrt.org/) that the builds of
[Enkrnett](https://github.com/nabbisen/enkrnett) read: Image Builders, SDKs and packages. It
holds their source beside them. It exists so that an Enkrnett release can be rebuilt, byte for
byte, for as long as anyone needs to.

## What this is not

| It is not | Go to |
|---|---|
| A release of Enkrnett. There is no firmware to install here | The releases of the Enkrnett repository |
| A package feed. The files have no names and no index, and a router cannot install from here | OpenWrt's own feeds |
| A source of current OpenWrt packages. These files are kept as they were on the day a build's inputs were fixed; many have been replaced upstream since, some for security reasons | OpenWrt's download server |

## How it is laid out

One release per lock of Enkrnett's inputs, named by the OpenWrt point release of its archives
and a serial: `25.12.5-1`.

In a release, every file is an asset named by its SHA-256, in lower case: the files a build
reads and the files of their source alike. Nothing else addresses a file:

```
https://github.com/<this repository>/releases/download/<release>/<sha256>
```

Two more assets are for people:

| Asset | Content |
|---|---|
| `INDEX.tsv` | For each file: hash, size, file name, and where it was read from |
| `SOURCE.md` | Where the source of every file in this release is: in the same release. It names each part |

A release is complete and is never changed after it is published. Nothing is removed.

## Is a file what it claims to be?

Do not trust this repository for that. The lock in the Enkrnett repository
(`openwrt/lock/`) names every file by its hash; a file is right when its SHA-256 is the name it
was fetched by, and that name is in the lock. Enkrnett's build checks this for every file,
every time.

## Licences and source

The files are OpenWrt's, passed on unchanged. Each package has its own licence. `SOURCE.md` of
each release names, for every package, its version, the directory of its recipe in OpenWrt's
source and the licence it states.

The source is not offered on request: it is here. Each release holds OpenWrt's source tree at
the revisions `SOURCE.md` names, OpenWrt's record of each build's configuration, and every
archive of original source that the recipes name. `SOURCE.md` says which file is which, and how
exactly the trees match the files.

If a file is missing, or is not what `SOURCE.md` says it is, tell the Enkrnett project:
https://github.com/nabbisen/enkrnett/issues.
