"""Offline paired lagged-speed experiment; expects completed card reference."""
import bisect,csv,hashlib,math,random,statistics as st,sys
from collections import defaultdict
from pathlib import Path

def read(p):
    with open(p,encoding='utf-8-sig',newline='') as f:return list(csv.DictReader(f))
def save(p,rows):
    with p.open('x',encoding='utf-8',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
def history():
    docs={d['document_id']:d for d in read('outputs/pdf_full/input_manifest.csv')};groups=defaultdict(list);hist=defaultdict(list)
    for r in read('outputs/pdf_full/jumps_validated.csv'):
        d=docs[r['document_id']];assert r['validation_class']=='validated' and d['race_id']==r['race_id'];
        if d['session_type']!='competition' or d['is_qual']!='FALSE' or r['identity_status']!='resolved_bib' or r['duplicate_identity']!='False' or r['status']!='OK' or not r['speed_kmh'] or not r['gate'] or not r['fis_code']:continue
        groups[d['date'],int(r['race_id']),int(r['round']),r['gate']].append((r['fis_code'],float(r['speed_kmh'])))
    for (date,rid,rnd,gate),rs in groups.items():
        if len(rs)<5:continue
        vals=[x for _,x in rs];sd=st.stdev(vals);mu=st.mean(vals)
        if sd:
            for code,x in rs:hist[code].append((date,rid,rnd,(x-mu)/sd))
    for v in hist.values():v.sort()
    return hist
def feature(hist,code,date):
    h=hist.get(code,());k=bisect.bisect_left(h,(date,));v=h[max(0,k-10):k];return len(v),sum(x[-1] for x in v)/(len(v)+5)
def metrics(score,ranks):
    v=[math.exp(2.5*(s-max(score))) for s in score];pw=[s/sum(v) for s in v];loss=[]
    for i,si in enumerate(score):
        for k in range(i+1,len(score)):
            p=1/(1+math.exp(-1.5*(si-score[k])));p=max(1e-6,min(1-1e-6,p));loss.append(-math.log(p if ranks[i]<ranks[k] else 1-p))
    return -math.log(max(1e-6,pw[ranks.index(min(ranks))])),st.mean(loss),pw

def main(root):
    gate=read(root/'independent_card_gate.csv');assert len(gate)==1 and max(float(v) for v in gate[0].values())<1e-8
    paths=sorted(root.glob('field_*.csv'));assert len(paths)==int((root/'REFERENCE_COMPLETE').read_text());out=root/'speed';out.mkdir();hist=history();pred=[];coverage=[];records=[];grid=[0,-.05,.05,-.10,.10]
    for path in [root/'fields_W.csv',*paths]:
        groups=defaultdict(list)
        for r in read(path):groups[r['race_id']].append(r)
        for rid,rows in groups.items():
            r=rows[0];meta={k:r[k] for k in ('race_id','gender','date','season','hill_type','venue')};assert int(r['season']) in (2020,2021,2022,2025,2026)
            fs=[feature(hist,t['fis_code'],r['date']) for t in rows];covered=[i for i,(n,x) in enumerate(fs) if n];coverage.append(dict(**meta,field=len(rows),covered=len(covered)))
            if r['gender']=='W':continue
            scores=[float(t['s_blend']) for t in rows];ranks=[float(t['rank']) for t in rows];w,h,p=metrics(scores,ranks);assert max(abs(w-float(r['ref_win_ll'])),abs(h-float(r['ref_h2h_ll'])),max(abs(x-float(t['pwin'])) for x,t in zip(p,rows)))<1e-8
            x=[t[1] for t in fs];null=x.copy();ix=covered.copy();random.Random(421+int(rid)).shuffle(ix)
            for i,k in zip(covered,ix):null[i]=x[k]
            records.append((meta,rows,scores,ranks,fs,x,null))
    save(out/'coverage.csv',coverage); strata=defaultdict(list)
    for r in coverage:strata[r['gender'],r['season'],r['hill_type']].append(r)
    save(out/'coverage_strata.csv',[dict(gender=g,season=s,hill_type=h,races=len(rs),entrants=sum(r['field'] for r in rs),covered=sum(r['covered'] for r in rs),majority_races=sum(2*r['covered']>=r['field'] for r in rs)) for (g,s,h),rs in sorted(strata.items())]);fits=[];best={}
    for label in ('speed','shuffle'):
        for c in grid:
            v=[]
            for m,rs,s,r,fs,x,n in records:
                if m['season']=='2025':v.append(sum(metrics([a+c*b for a,b in zip(s,x if label=='speed' else n)],r)[:2]))
            fits.append(dict(model=label,coef=c,fit_loss=st.mean(v)))
        best[label]=min((v for v in fits if v['model']==label),key=lambda v:v['fit_loss'])['coef']
    save(out/'fit.csv',fits);paired=[]
    for m,rs,s,r,fs,x,n in records:
        stat=dict(m);stat['covered_fraction']=sum(i>0 for i,_ in fs)/len(s);pcols={}
        for label,c,feat in [('base',0,x),('speed',best['speed'],x),('shuffle',best['shuffle'],n)]:
            sc=[a+c*b for a,b in zip(s,feat)];w,h,p=metrics(sc,r);stat[label+'_win']=w;stat[label+'_h2h']=h;pcols[label]=p
        paired.append(stat)
        for i,t in enumerate(rs):pred.append(dict(**m,fis_code=t['fis_code'],base_score=s[i],n_prior=fs[i][0],speed=x[i],shuffle=n[i],**{k+'_pwin':v[i] for k,v in pcols.items()}))
    save(out/'paired.csv',paired);save(out/'predictions.csv',pred);summary=[];dev=[v for v in paired if v['season']!='2025']; sets={'dev':dev,'covered_dev':[v for v in dev if v['covered_fraction']>=.5]};sets.update({str(s):[v for v in dev if v['season']==str(s)] for s in (2020,2021,2022,2026)});sets.update({'omit '+venue:[v for v in dev if v['venue']!=venue] for venue in sorted({v['venue'] for v in dev})})
    for split,rs in sets.items():
        if not rs:continue
        for base in ('base','shuffle'):
            for metric in ('win','h2h'):
                delta=[v['speed_'+metric]-v[base+'_'+metric] for v in rs];rng=random.Random(107);boot=sorted(st.fmean(rng.choices(delta,k=len(delta))) for _ in range(5000)) if split in ('dev','covered_dev') else [];summary.append(dict(split=split,comparator=base,metric=metric,n=len(rs),delta=st.mean(delta),lo=boot[125] if boot else '',hi=boot[4874] if boot else ''))
    save(out/'summary.csv',summary);print(best,summary[:8]);files=[Path(__file__),Path('scripts/batch2_live_reference.R'),Path('config/settings.yml'),*Path('R').glob('*.R'),*Path('data/processed').glob('*.rds'),Path('outputs/pdf_full/input_manifest.csv'),Path('outputs/pdf_full/jumps_validated.csv'),*paths];save(out/'hashes.csv',[dict(path=str(p),sha256=hashlib.sha256(p.read_bytes()).hexdigest()) for p in files]);(out/'COMPLETE').write_text(sys.version)
if __name__=='__main__':main(Path(sys.argv[1]))
