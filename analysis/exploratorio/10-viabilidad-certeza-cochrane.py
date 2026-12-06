# Exploratorio (2-dic-2026): extrae de los resúmenes de Cochrane las frases con efecto y certeza GRADE.
# Entrada: corpus de Staleness (Europe PMC). Salida: analysis/data/cochrane/certezas-resumenes.csv
import json, re, csv, os, sys
CORPUS = sys.argv[1]
os.makedirs("analysis/data/cochrane", exist_ok=True)
V = {}
for l in open(os.path.join(CORPUS, "versions.jsonl")):
    r = json.loads(l); V[(r["review_id"], r["version"])] = r
cert = r"(high|moderate|low|very[- ]low)[- ](?:certainty|quality)"
eff = r"\b(RR|OR|risk ratio|odds ratio|MD|SMD|mean difference|standardi[sz]ed mean difference|HR|hazard ratio)\s*[=:]?\s*(-?\d+\.?\d*)\s*,?\s*(?:\(?95%\s*(?:confidence interval|CI)\)?\s*[,:]?\s*)?\(?\s*(-?\d+\.?\d*)\s*(?:to|-|–)\s*(-?\d+\.?\d*)"
filas = []
for (rid, ver), r in V.items():
    a = r.get("abstract") or ""
    for m in re.finditer(eff, a, re.I):
        ventana = a[m.end(): m.end() + 260]
        c = re.search(cert, ventana, re.I)
        fin = re.search(eff, ventana, re.I)
        if c and (not fin or c.start() < fin.start()):
            filas.append([rid, ver, r.get("date"), m.group(1), m.group(2), m.group(3), m.group(4),
                          c.group(1).lower().replace(" ", "-"), a[max(0, m.start() - 160): m.start()].replace("\n", " ")])
with open("analysis/data/cochrane/certezas-resumenes.csv", "w", newline="") as f:
    w = csv.writer(f); w.writerow(["review_id", "version", "fecha", "medida", "est", "lo", "hi", "certeza", "contexto_previo"]); w.writerows(filas)
print("frases efecto+certeza:", len(filas), "versiones:", len({(x[0], x[1]) for x in filas}), "revisiones:", len({x[0] for x in filas}))
