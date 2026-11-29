#!/usr/bin/env python3
"""
Telemetria do RoboTrader Salomao v1.6.1.

Uso:
    python3 analise_salomao.py --pasta /caminho/com/os/logs [--saida relatorio.md]

Lê os Salomao_log_<ATIVO>.csv (e, se existir, Salomao_sim_<ATIVO>.json) e gera:
  1. Por ativo: TP, SL, win rate, ordens enviadas e bloqueadas
  2. Tempo: duração média (abertura -> fechamento) e lucro por janela de horário
  3. Bloqueios (SEG e filtros) agrupados por motivo
  4. Matemática: fator de lucro, expectância, média de ganho vs média de perda (em R)

IMPORTANTE sobre as fontes de dado (ver relatório):
  - Os logs do EA registram o RESULTADO (TP/SL) apenas das sombras (pin bars
    descartados pelo filtro de corpo). Os trades reais enviados aparecem como
    "ordem enviada", mas o EA NAO registra o fechamento deles (Bloco F ausente).
    Por isso o script reporta as duas populações separadamente.
  - Sombra = sinal que o filtro de corpo rejeitou. Mede o que aconteceria se o
    filtro não existisse; não mede o desempenho dos trades que o robô executou.
"""

import argparse
import collections
import csv
import glob
import json
import math
import os
import re
from datetime import datetime

RE_ID = re.compile(r"ID=(\d+)")
RE_R = re.compile(r"R_bruto=(-?[\d.]+)")
RE_SPREAD = re.compile(r"spread_abertura=([\d.]+)")
RE_DIST = re.compile(r"dist_new=([\d.]+)")

SESSOES = [("madrugada", 0, 9), ("londres", 10, 14), ("ny_tarde", 15, 23)]


def faixa_de_hora(h):
    """Mesma convenção do EA: londres a partir de 10h, NY a partir de 15h (servidor)."""
    for nome, ini, fim in SESSOES:
        if ini <= h <= fim:
            return nome
    return "madrugada"


def parse_ts(s):
    return datetime.strptime(s, "%Y.%m.%d %H:%M:%S")


def classifica_seg(motivo_txt):
    """Agrupa a mensagem de bloqueio em uma categoria legível."""
    t = motivo_txt.lower()
    if "limite de posicoes" in t:
        return "limite de posicoes"
    if "risco agregado" in t:
        return "risco agregado"
    if "noticia" in t or "notícia" in t:
        return "noticia"
    if "ordcalcprofit" in t:
        return "OrderCalcProfit falhou"
    if "drawdown" in t:
        return "drawdown na re-checagem"
    if "lote abaixo" in t:
        return "lote abaixo do minimo"
    if "margem" in t:
        return "margem insuficiente"
    if "spread" in t:
        return "spread alto"
    if "swap" in t:
        return "swap abusivo"
    if "limite_diario" in t or "trades_hoje" in t:
        return "limite diario"
    return "outro: " + motivo_txt[:60]


def carrega_log(caminho):
    with open(caminho, encoding="utf-8", errors="replace", newline="") as f:
        return list(csv.DictReader(f))


def analisa_simbolo(ativo, linhas):
    """Retorna um dicionário com todas as métricas de um ativo."""
    r = {"ativo": ativo}

    # --- 1. Ordens reais (enviadas / bloqueadas) ---
    r["ordens_enviadas"] = sum(1 for x in linhas if x["modulo"] == "M7" and x["decisao"] == "enviada")
    r["ordens_bloqueadas_M7"] = sum(1 for x in linhas if x["modulo"] == "M7" and x["decisao"] == "bloqueada")

    # --- 2. Bloqueios por motivo ---
    bloq = collections.Counter()
    for x in linhas:
        if x["modulo"] == "SEG" and x["decisao"] in ("bloqueada", "bloqueado", "abortado", "aviso"):
            bloq[classifica_seg(x["erro"])] += 1
        elif x["modulo"] == "M2" and x["motivo"] == "filtro_spread":
            bloq["spread alto (filtro M2)"] += 1
        elif x["modulo"] == "M10" and x["decisao"] == "abortado":
            bloq["swap abusivo"] += 1
        elif x["modulo"] == "M6" and x["decisao"] == "abortado":
            bloq[classifica_seg(x["erro"])] += 1
        elif x["modulo"] == "M7" and x["decisao"] == "bloqueada":
            bloq["M7: " + x["erro"][:40]] += 1
        elif x["modulo"] == "M0" and x["motivo"] == "limite_diario":
            bloq["limite diario (sinal descartado)"] += 1
        elif x["modulo"] == "M0" and x["motivo"] == "on_tick" and x["decisao"] == "bloqueado":
            bloq["bloqueio global (" + x["erro"][:30] + ")"] += 1
    r["bloqueios"] = bloq

    # --- 3. Sombras: abertura e fechamento por ID ---
    abertas = {}
    fechadas = {}
    for x in linhas:
        if x["modulo"] != "M2" or not x["motivo"].startswith("pin_body_dir_sombra"):
            continue
        m = RE_ID.search(x["erro"])
        if not m:
            continue
        sid = m.group(1)
        if x["decisao"] == "aberta":
            ds = RE_DIST.search(x["erro"])
            sp = RE_SPREAD.search(x["erro"])
            abertas[sid] = {
                "t_open": parse_ts(x["timestamp"]),
                "dist": float(ds.group(1)) if ds else None,
                "spread": float(sp.group(1)) if sp else None,
            }
        elif x["decisao"].startswith("fechada_"):
            rr = RE_R.search(x["erro"])
            fechadas[sid] = {
                "t_close": parse_ts(x["timestamp"]),
                "tipo": "TP" if x["decisao"] == "fechada_TP" else "SL",
                "R": float(rr.group(1)) if rr else None,
            }

    trades = []
    for sid, f in fechadas.items():
        a = abertas.get(sid)
        t_open = a["t_open"] if a else None
        dur_min = (f["t_close"] - t_open).total_seconds() / 60.0 if t_open else None
        trades.append({"id": sid, **f, "t_open": t_open, "dur_min": dur_min,
                       "spread": a["spread"] if a else None})
    trades.sort(key=lambda t: t["t_close"])
    r["sombras"] = trades
    r["sombras_abertas_no_fim"] = len(abertas) - len(fechadas)

    # --- 4. Métricas de performance das sombras ---
    rs = [t["R"] for t in trades if t["R"] is not None]
    tp = sum(1 for t in trades if t["tipo"] == "TP")
    sl = sum(1 for t in trades if t["tipo"] == "SL")
    r["tp"], r["sl"] = tp, sl
    r["win_rate"] = 100.0 * tp / (tp + sl) if (tp + sl) else 0.0
    ganhos = [x for x in rs if x > 0]
    perdas = [x for x in rs if x < 0]
    r["R_medio"] = sum(rs) / len(rs) if rs else 0.0
    r["R_medio_ganho"] = sum(ganhos) / len(ganhos) if ganhos else 0.0
    r["R_medio_perda"] = sum(perdas) / len(perdas) if perdas else 0.0
    soma_g, soma_p = sum(ganhos), abs(sum(perdas))
    r["fator_lucro"] = soma_g / soma_p if soma_p > 0 else float("inf") if soma_g > 0 else 0.0
    wr = (len(ganhos) / len(rs)) if rs else 0.0
    r["expectancia_R"] = wr * r["R_medio_ganho"] + (1 - wr) * r["R_medio_perda"]
    r["payoff"] = (r["R_medio_ganho"] / abs(r["R_medio_perda"])) if r["R_medio_perda"] else 0.0

    # sequência máxima de perdas
    seq = max_seq = 0
    for t in trades:
        if t["tipo"] == "SL":
            seq += 1
            max_seq = max(max_seq, seq)
        else:
            seq = 0
    r["max_seq_perdas"] = max_seq

    # --- 5. Duração ---
    durs = [t["dur_min"] for t in trades if t["dur_min"] is not None]
    r["dur_media_min"] = sum(durs) / len(durs) if durs else 0.0
    r["dur_media_TP_min"] = _media([t["dur_min"] for t in trades if t["tipo"] == "TP" and t["dur_min"] is not None])
    r["dur_media_SL_min"] = _media([t["dur_min"] for t in trades if t["tipo"] == "SL" and t["dur_min"] is not None])
    r["pct_menor_3min"] = 100.0 * sum(1 for d in durs if d < 3) / len(durs) if durs else 0.0

    # --- 6. Sessão (pelo horário de FECHAMENTO, igual ao EA) ---
    sess = collections.defaultdict(lambda: {"n": 0, "TP": 0, "SL": 0, "R": 0.0})
    for t in trades:
        s = sess[faixa_de_hora(t["t_close"].hour)]
        s["n"] += 1
        s[t["tipo"]] += 1
        s["R"] += t["R"] or 0.0
    r["sessoes"] = dict(sess)

    # --- 7. Concentração de lucro por dia ---
    por_dia = collections.defaultdict(float)
    for t in trades:
        por_dia[t["t_close"].date()] += t["R"] or 0.0
    r["R_por_dia"] = dict(por_dia)
    total_pos = sum(v for v in por_dia.values() if v > 0)
    melhor = max(por_dia.values()) if por_dia else 0.0
    r["pct_lucro_melhor_dia"] = 100.0 * melhor / total_pos if total_pos > 0 else 0.0

    # --- 8. Spread (sombras) ---
    sps = [t["spread"] for t in trades if t["spread"] is not None]
    r["spread_medio"] = _media(sps)

    return r


def _media(xs):
    xs = [x for x in xs if x is not None]
    return sum(xs) / len(xs) if xs else 0.0


def le_json_sim(pasta, ativo):
    caminho = os.path.join(pasta, f"Salomao_sim_{ativo}.json")
    if not os.path.exists(caminho):
        return None
    with open(caminho, encoding="utf-8") as f:
        return json.load(f)


def verifica_config(pasta, ativos):
    """Checa sinais de configuração a partir do log (modo, filtros, lista de tickets)."""
    alertas = []
    for a in ativos:
        caminho = os.path.join(pasta, f"Salomao_log_{a}.csv")
        if not os.path.exists(caminho):
            continue
        linhas = carrega_log(caminho)
        modo = [x["motivo"] + " " + x["erro"] for x in linhas if x["motivo"].startswith("modo=")]
        if modo:
            alertas.append(f"{a}: {modo[0]}")
        js = le_json_sim(pasta, a)
        if js and len(js.get("tickets_reais", [])) >= 64:
            alertas.append(f"{a}: tickets_reais atingiu o limite de 64 (lista truncada, ver Relatório)")
    return alertas


def formata_relatorio(res_list, alertas):
    out = []
    out.append("# Telemetria do Salomao\n")
    out.append("## 0. Fonte dos dados\n")
    for a in alertas:
        out.append(f"- {a}")
    out.append("")

    out.append("## 1. Por ativo: TP, SL e win rate (sombras)\n")
    out.append("| Ativo | Ordens enviadas | Sombras fechadas | TP | SL | Win rate | Fator de lucro | Expectância (R) | Payoff | Sequência máx. SL |")
    out.append("|---|---|---|---|---|---|---|---|---|---|")
    for r in res_list:
        fl = "inf" if r["fator_lucro"] == float("inf") else f"{r['fator_lucro']:.2f}"
        out.append(f"| {r['ativo']} | {r['ordens_enviadas']} | {r['tp']+r['sl']} | {r['tp']} | {r['sl']} | "
                   f"{r['win_rate']:.1f}% | {fl} | {r['expectancia_R']:+.3f} | {r['payoff']:.2f} | {r['max_seq_perdas']} |")
    out.append("")

    out.append("## 2. Tempo de operação e sessões (sombras, horário de fechamento do servidor)\n")
    out.append("| Ativo | Duração média (min) | Média TP (min) | Média SL (min) | % abaixo de 3 min |")
    out.append("|---|---|---|---|---|")
    for r in res_list:
        out.append(f"| {r['ativo']} | {r['dur_media_min']:.0f} | {r['dur_media_TP_min']:.0f} | "
                   f"{r['dur_media_SL_min']:.0f} | {r['pct_menor_3min']:.1f}% |")
    out.append("")
    out.append("| Ativo | Sessão | Fechamentos | TP | SL | Soma de R |")
    out.append("|---|---|---|---|---|---|")
    for r in res_list:
        for nome in ("madrugada", "londres", "ny_tarde"):
            s = r["sessoes"].get(nome, {"n": 0, "TP": 0, "SL": 0, "R": 0.0})
            out.append(f"| {r['ativo']} | {nome} | {s['n']} | {s['TP']} | {s['SL']} | {s['R']:+.2f} |")
    out.append("")

    out.append("## 3. Bloqueios por motivo\n")
    for r in res_list:
        out.append(f"### {r['ativo']}")
        if not r["bloqueios"]:
            out.append("- nenhum bloqueio registrado")
        for motivo, n in sorted(r["bloqueios"].items(), key=lambda x: -x[1]):
            out.append(f"- {motivo}: {n}")
        out.append("")

    out.append("## 4. Concentração de lucro\n")
    out.append("| Ativo | % do lucro positivo no melhor dia | Dias com sombra fechada |")
    out.append("|---|---|---|")
    for r in res_list:
        out.append(f"| {r['ativo']} | {r['pct_lucro_melhor_dia']:.1f}% | {len(r['R_por_dia'])} |")
    out.append("")
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser(description="Telemetria do Salomao")
    ap.add_argument("--pasta", required=True, help="pasta com Salomao_log_*.csv e Salomao_sim_*.json")
    ap.add_argument("--saida", default=None, help="arquivo .md de saída (opcional)")
    args = ap.parse_args()

    caminhos = sorted(glob.glob(os.path.join(args.pasta, "Salomao_log_*.csv")))
    ativos = []
    res_list = []
    for c in caminhos:
        nome = os.path.basename(c)
        if nome == "Salomao_log_ACCOUNT.csv":
            continue
        ativo = nome[len("Salomao_log_"):-len(".csv")]
        ativos.append(ativo)
        res_list.append(analisa_simbolo(ativo, carrega_log(c)))

    alertas = verifica_config(args.pasta, ativos)
    texto = formata_relatorio(res_list, alertas)
    print(texto)
    if args.saida:
        with open(args.saida, "w", encoding="utf-8") as f:
            f.write(texto)
        print(f"\n[relatório salvo em {args.saida}]")


if __name__ == "__main__":
    main()
