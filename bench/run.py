import argparse,csv,random,statistics
def simulate(rng,variant,run):
    callback_ms=max(400,rng.gauss(2900 if variant=="flynch" else 5200,700));attempted=rng.randint(35_000,90_000);local_cap=60_000 if variant=="flynch" else 10**9;accepted=min(attempted,local_cap);stale=max(0,accepted-50_000)
    return {"mode":"simulation","variant":variant,"run":run,"callback_ms":round(callback_ms),"attempted_kusd":attempted,"accepted_kusd":accepted,"stale_kusd":stale,"local_reject_kusd":attempted-accepted}
def main():
    p=argparse.ArgumentParser();p.add_argument("--runs",type=int,default=60);p.add_argument("--output",default="results.csv");a=p.parse_args();rng=random.Random(0xF17C);rows=[simulate(rng,v,i+1) for v in("baseline","flynch") for i in range(a.runs)]
    with open(a.output,"w",newline="") as f:w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
    for v in("baseline","flynch"):
        xs=[r for r in rows if r["variant"]==v];print(v,{"runs":len(xs),"median_callback_ms":statistics.median(r["callback_ms"] for r in xs),"mean_stale_kusd":round(statistics.mean(r["stale_kusd"] for r in xs),1)})
if __name__=="__main__":main()
