## Reproduction for Tuwunel DNS issue

### How to run

#### Prerequisite

- Podman >= 5.0, configured for rootless usage

#### Run

```sh
git clone https://github.com/alaviss/tuwunel-dns-bug.git
cd tuwunel-dns-bug
./test.sh
```

### Notes

- After `./test.sh` is run, a `containers.log` file will be generated with logs from all containers run.
- If `dns_min_ttl` line in `tuwunel.toml` is uncommented, the test will succeed.
