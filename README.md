# Datalust Helm charts

[Helm is a package manager for Kubernetes](https://helm.sh/). This repository contains the officially supported Helm chart
for [Seq](https://datalust.co/seq), a search and analysis server for logs, traces, and metrics.

**For details of how to get started with Seq in Kubernetes, check out [the documentation](https://docs.datalust.co/docs/using-helm).**

Also see the `samples` directory here for a practical walkthrough.

## Testing

CI lints and installs the chart with [chart-testing](https://github.com/helm/chart-testing) (`ct`) on [kind](https://kind.sigs.k8s.io/) clusters.
To run the same checks locally, install `helm`, `kubectl`, `kind`, `ct`, `yamllint` and `yamale`, then from the repository root:

```bash
kind create cluster --name chart-testing
ct lint --config ct.yaml       # lints the chart with each charts/seq/ci/*-values.yaml file
ct install --config ct.yaml    # installs each of those cases and runs `helm test`
scripts/check-renders.sh       # validates renders of those cases and test/render/*-values.yaml against the cluster
```

`helm test` runs the pod defined in `charts/seq/templates/tests`. By default it only checks Seq's `/health` endpoint and
that each enabled port accepts connections, so it's safe to run against a real deployment. Further checks are opt-in:

- `tests.api` calls Seq's API, without storing anything;
- `tests.sendEvents` sends test events, which are stored in Seq;
- `tests.checkFirstRunSettings` checks that first-run settings such as the admin password took effect, which only
  holds for a fresh install.

The `charts/seq/ci/default-values.yaml` case runs the default checks, and the other cases turn all three on.

`datalust/seq-input-syslog` is only published for linux/amd64. On an ARM64 machine, add
`--helm-extra-set-args '--set syslog.enabled=false'` to `ct install`.

## Acknowledgements

This chart was originally published [in the Helm v1 repository](https://github.com/helm/charts/tree/master/stable/seq), with contributions from @adamchester, @cpanato, @emmekappa, @gertjvr, @ggmaresca, @jonstelly, @KodrAus and @msschl :star_struck:.
