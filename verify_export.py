"""Check the combined LEMIS export and write three filtered views. Run with Python 3."""
import csv
import math
import re
from collections import Counter, defaultdict
from pathlib import Path

root = Path(__file__).resolve().parent
source = root / 'job_lBecL2GAyD0js2DaKyaURLb-sLj3.csv'
with source.open(newline='',encoding='utf-8-sig') as f:
    data = list(csv.DictReader(f))
species = [x for x in data if x['result_type']=='Species']
byunit = [x for x in data if x['result_type']=='Route']
keys = ['species_code','country_origin','purpose']
totals = ['baseline_shipments','shipments_2013','shipment_change','growth_pct',
          'baseline_value_usd','value_2013_usd','value_change_usd',
          'baseline_refusal_pct','refusal_2013_pct','refusal_change_pp']
qty = ['unit','baseline_quantity','quantity_2013','quantity_change']
groups = defaultdict(list)
def number(x):
    return None if x=='' else float(x)
def same(actual, expected, tol=0.000001):
    if actual is None or expected is None:
        assert actual==expected,(actual,expected)
    else:
        assert math.isclose(actual,expected,rel_tol=0,abs_tol=tol),(actual,expected)
assert len(data)==len(species)+len(byunit)==1917
for row in data:
    for older,later,diff,tolerance in [
        ('baseline_shipments','shipments_2013','shipment_change',0.000001),
        ('baseline_quantity','quantity_2013','quantity_change',0.000001),
        ('baseline_value_usd','value_2013_usd','value_change_usd',0.010001),
        ('baseline_refusal_pct','refusal_2013_pct','refusal_change_pp',0.000101)]:
        old,new,delta = [number(row[c]) for c in [older,later,diff]]
        same(delta,None if old is None or new is None else new-old,tolerance)
    n,base = int(row['shipments_2013']),float(row['baseline_shipments'])
    same(number(row['growth_pct']),100*(n-base)/base if base else None,0.005001)
    assert 0<=float(row['refusal_2013_pct'])<=100
    if row['result_type']=='Route':
        key=tuple(row[k] for k in keys)
        assert all(key) and row['unit'] and n>0
        assert int(row['selected_route_count'])==1850
        if base==0:
            assert row['route_status']=='New' and row['baseline_refusal_pct']==''
        else:
            assert n>=10 and n>=1.25*base and row['route_status']=='Fast growing'
        groups[key].append(row)
    else:
        assert n>=10 and base>0 and row['value_2013_usd'] and row['origin_countries_2013']
        assert 0<=float(row['priority_score'])<=100
        reason = row['reason_for_attention']
        ranks=re.findall(r'rank (\d+) of 248',reason)
        assert len(ranks)==2 and 1<=int(ranks[0])<=int(ranks[1])<=248
        factors = [str(n)+' shipments',f"USD {float(row['value_2013_usd']):.2f} reported value",
                   f"{float(row['refusal_2013_pct']):.2f}% refusal rate",
                   f"{float(row['growth_pct']):.2f}% shipment growth",
                   row['origin_countries_2013']+' recorded origin codes']
        assert sum(x+' (rank ' in reason for x in factors)==2,reason
assert [int(x['priority_rank']) for x in species]==list(range(1,21))
assert len({x['species_code'] for x in species})==20
assert species==sorted(species,key=lambda x:(-float(x['priority_score']),x['species_code']))
counts=Counter(len(v) for v in groups.values())
assert counts=={1:1805,2:43,3:2}
routes=[]
for a in groups.values():
    assert len({x['unit'] for x in a})==len(a)
    assert [int(x['unit_row']) for x in a]==list(range(1,len(a)+1))
    for col in totals+['route_status','species_name']:
        assert len({x[col] for x in a})==1,col
    combined=dict(a[0])
    for pos,row in enumerate(a,1):
        for k in qty:
            combined[k+'_'+str(pos)] = row[k]
    routes.append(combined)
assert Counter(x['route_status'] for x in routes)=={'New':1733,'Fast growing':117}
def write(name,records,fields):
    with (root / name).open('w',encoding='utf-8-sig',newline='') as handle:
        out = csv.DictWriter(handle,fieldnames=fields,extrasaction='ignore')
        out.writeheader()
        out.writerows(records)
route_fields = ['species_code','species_name','country_origin','purpose','route_status']
write('Selected_Routes.csv', routes, route_fields+totals+[c+'_'+str(i) for i in (1,2,3) for c in qty])
write('Route_Quantities.csv',byunit,route_fields+qty)
write('Top_20_Species_Codes.csv',species,
      ['priority_rank','species_code','species_name','priority_score','reason_for_attention',
       'origin_countries_2013']+totals)
print('Export checks passed. 1,850 routes, 1,897 route/unit pairs, 20 ranked codes with reasons.')
print('Checks cover exported rows only. Recomputing ranks for all 248 codes requires the source table.')
