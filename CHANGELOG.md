# Changelog

All notable changes to this project are documented here.
Format loosely follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

## [Unreleased]

### Added
- `--lan` flag for `start.sh`: binds the server to `0.0.0.0` instead of `127.0.0.1` and prints the LAN IP on startup, so Sitrep can run on a home lab server and be reached from other devices on the network. No auth in front of it, so it's meant for trusted networks only.
