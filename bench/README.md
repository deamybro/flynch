# Benchmarks

`run.py` produces reproducible row-level CSV evidence for 60 runs per variant. The checked-in
model is explicitly labelled `simulation`; it is not presented as live Omni latency. Live receipts
are recorded separately under `evidence/`.

```bash
python run.py --runs 60 --output results.csv
```

