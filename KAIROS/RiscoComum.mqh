//+------------------------------------------------------------------+
//| RiscoComum.mqh - funções compartilhadas pelos robôs                |
//| Incluir com: #include "RiscoComum.mqh" (mesma pasta do .mq5)      |
//+------------------------------------------------------------------+
#ifndef RISCO_COMUM_MQH
#define RISCO_COMUM_MQH

#define RISCO_COMUM_VERSAO "2.02"   // versão do módulo (ver log na inicialização)

#include <Trade\Trade.mqh>

//+------------------------------------------------------------------+
//| Arredonda o preço ao tick do símbolo                              |
//+------------------------------------------------------------------+
double RoundTick(const double x)
{
   double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(ts <= 0.0) return NormalizeDouble(x, _Digits);
   return NormalizeDouble(MathRound(x / ts) * ts, _Digits);
}

//+------------------------------------------------------------------+
//| Lucro de 1 unidade de preço por 1 lote, na moeda da conta         |
//+------------------------------------------------------------------+
double ValorUnidadePara(const string sym)
{
   double px = SymbolInfoDouble(sym, SYMBOL_BID);
   if(px <= 0.0) return 0.0;
   double lucro = 0.0;
   if(!OrderCalcProfit(ORDER_TYPE_BUY, sym, 1.0, px, px + 1.0, lucro)) return 0.0;
   return MathAbs(lucro);
}

//+------------------------------------------------------------------+
//| Há posição aberta no símbolo com o MAGIC deste robô?              |
//| Posições de outros robôs e manuais não bloqueiam a entrada.       |
//+------------------------------------------------------------------+
bool PosicaoDoRobo(const ulong magic)
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetTicket(i) == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) == magic) return true;
   }
   return false;
}

//+------------------------------------------------------------------+
//| Item 3: ajuste de SL/TP com nova tentativa e registro de falha    |
//+------------------------------------------------------------------+
bool AjustaTP(CTrade &t, const ulong ticket, const double sl, const double tp)
{
   for(int k = 0; k < 3; k++)
   {
      if(t.PositionModify(ticket, sl, tp)) return true;
      Sleep(100);
   }
   Print("ATENÇÃO: TP não aplicado no ticket ", ticket, " (",
         t.ResultRetcode(), " - ", t.ResultRetcodeDescription(), ")");
   return false;
}

//+------------------------------------------------------------------+
//| Saldo do início do dia, guardado por conta e data do servidor     |
//| prefixo: identifica o robô (ex.: "VIS_DAY_")                      |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| Dia contábil: a virada é Hora_Reset em horário de BRASÍLIA (UTC-3,|
//| sem horário de verão desde 2019). O horário vem do GMT da         |
//| plataforma; o fuso do computador não entra na regra.              |
//+------------------------------------------------------------------+
long SegundosReset(const string hhmm)
{
   if(StringLen(hhmm) != 5 || StringGetCharacter(hhmm, 2) != ':') return -1;
   for(int i = 0; i < 5; i++)
   {
      if(i == 2) continue;
      ushort ch = StringGetCharacter(hhmm, i);
      if(ch < '0' || ch > '9') return -1;
   }
   long h = StringToInteger(StringSubstr(hhmm, 0, 2));
   long mi = StringToInteger(StringSubstr(hhmm, 3, 2));
   if(h > 23 || mi > 59) return -1;
   return h * 3600 + mi * 60;
}

bool HoraResetValida(const string hhmm)
{
   return SegundosReset(hhmm) >= 0;
}

// diferença servidor - GMT, arredondada a 30 min (fusos de corretora são múltiplos de 30 min)
long OffsetServidor()
{
   long d = (long)(TimeCurrent() - TimeGMT());
   return (long)MathRound(d / 1800.0) * 1800;
}

// horário de Brasília (como data/hora "de parede") a partir de um horário do servidor
datetime ParaBrasilia(const datetime t_srv)
{
   return (datetime)((long)t_srv - OffsetServidor() - 3 * 3600);
}

// rótulo do dia contábil de um horário do servidor (muda na virada Hora_Reset)
string DiaContabil(const datetime t_srv, const string hhmm)
{
   long rs = SegundosReset(hhmm);
   if(rs < 0) rs = 0;
   return TimeToString((datetime)((long)ParaBrasilia(t_srv) - rs), TIME_DATE);
}

// horário do servidor em que começou o dia contábil atual (para filtrar o histórico)
datetime InicioDiaServidor(const string hhmm)
{
   long rs = SegundosReset(hhmm);
   if(rs < 0) rs = 0;
   long b = (long)ParaBrasilia(TimeCurrent()) - rs;
   long decorrido = ((b % 86400) + 86400) % 86400;
   return (datetime)((long)TimeCurrent() - decorrido);
}

// linha de diagnóstico: local, servidor, Brasília e virada configurada
string TextoHorarios(const string hhmm)
{
   return "Horários: local " + TimeToString(TimeLocal(), TIME_MINUTES) +
          " · servidor " + TimeToString(TimeCurrent(), TIME_MINUTES) +
          " · Brasília " + TimeToString(ParaBrasilia(TimeCurrent()), TIME_MINUTES) +
          " · virada " + hhmm + " (Brasília)";
}

//+------------------------------------------------------------------+
//| Saldo do início do dia contábil, guardado por conta e dia         |
//+------------------------------------------------------------------+
double SaldoInicialDiaPor(const string prefixo, const string hhmm)
{
   string k = prefixo + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" +
              DiaContabil(TimeCurrent(), hhmm);
   if(!GlobalVariableCheck(k)) GlobalVariableSet(k, AccountInfoDouble(ACCOUNT_BALANCE));
   return GlobalVariableGet(k);
}

//+------------------------------------------------------------------+
//| Item 1: só opera em conta HEDGING. Em netting, as pernas e as      |
//| parciais viram uma única posição e o gerenciamento não funciona.   |
//+------------------------------------------------------------------+
bool ContaCompativel(string &motivo)
{
   ENUM_ACCOUNT_MARGIN_MODE mm = (ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   if(mm == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING) return true;
   motivo = "Robô bloqueado: conta em modo " + EnumToString(mm) +
            ". É necessária conta HEDGING para gerenciar as pernas separadamente.";
   return false;
}

//+------------------------------------------------------------------+
//| Item 5: margem livre suficiente para o volume total da operação   |
//+------------------------------------------------------------------+
bool MargemOk(const ENUM_ORDER_TYPE tipo, const double lote, const double preco, string &motivo)
{
   double margem = 0.0;
   if(!OrderCalcMargin(tipo, _Symbol, lote, preco, margem))
   {
      motivo = "Margem: não foi possível calcular a exigência da operação.";
      return false;
   }
   double livre = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   if(margem > livre)
   {
      motivo = "Margem insuficiente: exige " + DoubleToString(margem, 2) +
               ", livre " + DoubleToString(livre, 2) + ". Operação não enviada.";
      return false;
   }
   return true;
}

//+------------------------------------------------------------------+
//| Item 6: número sequencial persistente das operações (por robô)    |
//| Não se repete, diferente do relógio, e sobrevive a reinícios.     |
//+------------------------------------------------------------------+
int ProximoNumeroOperacao(const string chave)
{
   double v = GlobalVariableCheck(chave) ? GlobalVariableGet(chave) : 0.0;
   v += 1.0;
   GlobalVariableSet(chave, v);
   return (int)v;
}

//+------------------------------------------------------------------+
//| Item 12: registro CSV. Arquivo <ROBO>_log.csv em MQL5/Files,      |
//| separador ';' e decimal ',' (padrão do Excel em português).        |
//+------------------------------------------------------------------+
string NumCsv(const double x, const int d)
{
   if(x == 0.0 || x == EMPTY_VALUE) return "";
   string s = DoubleToString(x, d);
   StringReplace(s, ".", ",");
   return s;
}

void LogLinha(const string robo, const string evento, const string lado,
              const double preco, const double stop, const double lote,
              const double r_res, const string info)
{
   string arq = robo + "_log.csv";
   bool novo = !FileIsExist(arq);
   int h = FileOpen(arq, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ);
   if(h == INVALID_HANDLE) { Print("LOG: não foi possível abrir ", arq, " (erro ", GetLastError(), ")"); return; }
   FileSeek(h, 0, SEEK_END);
   if(novo) FileWriteString(h, "data_hora;robo;evento;lado;preco;stop;lote;r_res;info\r\n");
   string linha = TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + ";" + robo + ";" + evento + ";" +
                  lado + ";" + NumCsv(preco, _Digits) + ";" + NumCsv(stop, _Digits) + ";" +
                  NumCsv(lote, 2) + ";" + NumCsv(r_res, 3) + ";" + info;
   FileWriteString(h, linha + "\r\n");
   FileClose(h);
}

//+------------------------------------------------------------------+
//| Registra os fechamentos (saídas) deste robô desde a última        |
//| execução. Usa o ticket do último deal (persistente). Na primeira   |
//| execução só marca o ponto de partida, sem gravar histórico antigo. |
//| R em dinheiro = R inicial (preço) x volume x valor da unidade.     |
//+------------------------------------------------------------------+
void RegistraFechamentos(const string robo, const string chave, const ulong magic)
{
   // ponteiro por robô E símbolo: instâncias em outros ativos não interferem
   string sufixo = "_" + chave + "_" + _Symbol;
   string kTkt = "LOG_TKT" + sufixo;
   string kTm  = "LOG_TM" + sufixo;
   bool primeira = !GlobalVariableCheck(kTkt);
   datetime desde = primeira ? (TimeCurrent() - 60 * 86400) : (datetime)GlobalVariableGet(kTm);
   if(!HistorySelect(desde, TimeCurrent() + 1)) return;

   ulong ultimo = primeira ? 0 : (ulong)GlobalVariableGet(kTkt);
   ulong maior = ultimo;
   datetime maior_tm = desde;
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
   {
      ulong dt = HistoryDealGetTicket(i);
      if(dt == 0) continue;
      if((ulong)HistoryDealGetInteger(dt, DEAL_MAGIC) != magic) continue;
      if(HistoryDealGetString(dt, DEAL_SYMBOL) != _Symbol) continue;
      // o ponteiro avança só com negócios deste robô neste símbolo
      if(dt > maior)
      {
         maior = dt;
         maior_tm = (datetime)HistoryDealGetInteger(dt, DEAL_TIME);
      }
      if(primeira) continue;
      if(dt <= ultimo) continue;
      long entrada = HistoryDealGetInteger(dt, DEAL_ENTRY);
      if(entrada != DEAL_ENTRY_OUT && entrada != DEAL_ENTRY_OUT_BY) continue;

      ulong pid = (ulong)HistoryDealGetInteger(dt, DEAL_POSITION_ID);
      double vol = HistoryDealGetDouble(dt, DEAL_VOLUME);
      double res = HistoryDealGetDouble(dt, DEAL_PROFIT) + HistoryDealGetDouble(dt, DEAL_COMMISSION) +
                   HistoryDealGetDouble(dt, DEAL_SWAP);
      double Rpx = 0.0;
      string kR = "RR_" + chave + "_" + IntegerToString((long)pid);
      if(GlobalVariableCheck(kR)) Rpx = GlobalVariableGet(kR);
      double vu = ValorUnidadePara(_Symbol);
      double r_res = (Rpx > 0.0 && vu > 0.0 && vol > 0.0) ? res / (Rpx * vol * vu) : EMPTY_VALUE;
      string lado = ((ENUM_DEAL_TYPE)HistoryDealGetInteger(dt, DEAL_TYPE) == DEAL_TYPE_SELL) ? "COMPRA" : "VENDA";
      LogLinha(robo, "FECHAMENTO", lado, HistoryDealGetDouble(dt, DEAL_PRICE), 0.0, vol, r_res,
               "posicao=" + IntegerToString((long)pid) + " motivo=" + HistoryDealGetString(dt, DEAL_COMMENT));
   }
   GlobalVariableSet(kTkt, (double)maior);
   GlobalVariableSet(kTm, (double)maior_tm);
}

//+------------------------------------------------------------------+
//| Item 13: estatísticas das operações fechadas, lidas do histórico  |
//| do terminal. Agrupa as pernas pelo número da operação no comentário|
//+------------------------------------------------------------------+
struct EstatRes
{
   int    n_hoje;     // operações fechadas hoje
   int    g_hoje;     // acertos hoje
   double r_hoje;     // soma em R das operações de hoje (com R conhecido)
   int    n_r_hoje;   // operações de hoje com R conhecido
   int    n;          // operações fechadas na janela
   int    ganhos;     // acertos na janela
   double exp_R;      // expectância em R (média por operação)
   int    n_R;        // operações na janela com R conhecido
   double payoff;     // média dos ganhos / média das perdas (em dinheiro)
   double dd;         // drawdown máximo, em dinheiro
   double res;        // resultado total, em dinheiro
};

struct OpTrade
{
   int      tn;       // número da operação
   double   vin;      // volume de entrada
   double   vout;     // volume já saído
   double   res;      // resultado acumulado (dinheiro)
   double   risco;    // risco inicial em dinheiro (R x volume x valor da unidade)
   bool     rok;      // todas as pernas têm R conhecido
   bool     fechada;  // todo o volume já saiu
   datetime t_fim;    // horário da última saída
};

//+------------------------------------------------------------------+
//| Número da operação no comentário (ex.: "V45-1x" -> 45)            |
//+------------------------------------------------------------------+
int NumeroOperacao(const string c)
{
   int n = StringLen(c);
   int i = 0;
   while(i < n && (StringGetCharacter(c, i) < '0' || StringGetCharacter(c, i) > '9')) i++;
   if(i >= n) return -1;
   int v = 0;
   while(i < n)
   {
      ushort ch = StringGetCharacter(c, i);
      if(ch < '0' || ch > '9') break;
      v = v * 10 + (int)(ch - '0');
      i++;
   }
   return v;
}

string NumTxt(const double x, const int d)
{
   string s = DoubleToString(x, d);
   StringReplace(s, ".", ",");
   return s;
}

//+------------------------------------------------------------------+
//| Calcula as estatísticas do magic deste robô na janela de dias     |
//+------------------------------------------------------------------+
void CalculaEstatisticas(const ulong magic, const string chave, const int dias, EstatRes &r, const string hhmm)
{
   ZeroMemory(r);
   datetime agora = TimeCurrent();
   datetime ini = agora - (datetime)dias * 86400;
   if(!HistorySelect(ini, agora + 1)) return;
   string hoje = DiaContabil(agora, hhmm);
   double vu = ValorUnidadePara(_Symbol);
   int nd = HistoryDealsTotal();

   OpTrade tr[];
   ulong pids[];
   int pidx[];
   int nt = 0, np = 0;

   // 1) entradas: agrupa as pernas pela operação
   for(int i = 0; i < nd; i++)
   {
      ulong dt = HistoryDealGetTicket(i);
      if(dt == 0) continue;
      if((ulong)HistoryDealGetInteger(dt, DEAL_MAGIC) != magic) continue;
      if(HistoryDealGetString(dt, DEAL_SYMBOL) != _Symbol) continue;
      if((long)HistoryDealGetInteger(dt, DEAL_ENTRY) != (long)DEAL_ENTRY_IN) continue;
      int tn = NumeroOperacao(HistoryDealGetString(dt, DEAL_COMMENT));
      if(tn < 0) continue;
      int k = -1;
      for(int j = 0; j < nt; j++) if(tr[j].tn == tn) { k = j; break; }
      if(k < 0)
      {
         nt++; ArrayResize(tr, nt); k = nt - 1;
         tr[k].tn = tn; tr[k].vin = 0.0; tr[k].vout = 0.0; tr[k].res = 0.0;
         tr[k].risco = 0.0; tr[k].rok = true; tr[k].fechada = false; tr[k].t_fim = 0;
      }
      ulong pid = (ulong)HistoryDealGetInteger(dt, DEAL_POSITION_ID);
      np++; ArrayResize(pids, np); ArrayResize(pidx, np);
      pids[np - 1] = pid; pidx[np - 1] = k;
      double vol = HistoryDealGetDouble(dt, DEAL_VOLUME);
      tr[k].vin += vol;
      tr[k].res += HistoryDealGetDouble(dt, DEAL_COMMISSION) + HistoryDealGetDouble(dt, DEAL_SWAP);
      double Rpx = 0.0;
      string kR = "RR_" + chave + "_" + IntegerToString((long)pid);
      if(GlobalVariableCheck(kR)) Rpx = GlobalVariableGet(kR);
      if(Rpx > 0.0) tr[k].risco += Rpx * vol * vu; else tr[k].rok = false;
   }

   // 2) saídas: acumula resultado e marca as operações fechadas (ordem cronológica, para o drawdown)
   double cum = 0.0, pico = 0.0;
   for(int i = 0; i < nd; i++)
   {
      ulong dt = HistoryDealGetTicket(i);
      if(dt == 0) continue;
      if((ulong)HistoryDealGetInteger(dt, DEAL_MAGIC) != magic) continue;
      if(HistoryDealGetString(dt, DEAL_SYMBOL) != _Symbol) continue;
      long e = HistoryDealGetInteger(dt, DEAL_ENTRY);
      if(e != (long)DEAL_ENTRY_OUT && e != (long)DEAL_ENTRY_OUT_BY) continue;
      ulong pid = (ulong)HistoryDealGetInteger(dt, DEAL_POSITION_ID);
      int k = -1;
      for(int j = 0; j < np; j++) if(pids[j] == pid) { k = pidx[j]; break; }
      if(k < 0) continue;
      tr[k].vout += HistoryDealGetDouble(dt, DEAL_VOLUME);
      tr[k].res  += HistoryDealGetDouble(dt, DEAL_PROFIT) + HistoryDealGetDouble(dt, DEAL_COMMISSION) +
                    HistoryDealGetDouble(dt, DEAL_SWAP);
      tr[k].t_fim = (datetime)HistoryDealGetInteger(dt, DEAL_TIME);
      if(!tr[k].fechada && tr[k].vout >= tr[k].vin - 1e-8)
      {
         tr[k].fechada = true;
         cum += tr[k].res;
         if(cum > pico) pico = cum;
         if(pico - cum > r.dd) r.dd = pico - cum;
      }
   }

   // 3) estatísticas sobre as operações fechadas
   double sg = 0.0, sl = 0.0, sR = 0.0;
   int ng = 0, nl = 0, nRc = 0;
   for(int j = 0; j < nt; j++)
   {
      if(!tr[j].fechada) continue;
      r.n++;
      r.res += tr[j].res;
      bool ganhou = (tr[j].res > 0.0);
      if(ganhou) { ng++; sg += tr[j].res; } else { nl++; sl += tr[j].res; }
      bool temR = (tr[j].rok && tr[j].risco > 0.0);
      if(temR) { nRc++; sR += tr[j].res / tr[j].risco; }
      if(DiaContabil(tr[j].t_fim, hhmm) == hoje)
      {
         r.n_hoje++;
         if(ganhou) r.g_hoje++;
         if(temR) { r.r_hoje += tr[j].res / tr[j].risco; r.n_r_hoje++; }
      }
   }
   r.ganhos = ng;
   r.n_R = nRc;
   r.exp_R = (nRc > 0) ? sR / nRc : 0.0;
   r.payoff = (ng > 0 && nl > 0) ? (sg / ng) / MathAbs(sl / nl) : 0.0;
}

//+------------------------------------------------------------------+
//| Desenha 4 linhas no canto inferior esquerdo do gráfico            |
//+------------------------------------------------------------------+
void DesenhaEstatisticas(const string nome, const int x, const int y, const EstatRes &r,
                         const string legenda, const int dias, const string hhmm)
{
   string l[5];
   l[1] = "Hoje: " + IntegerToString(r.n_hoje) + " operações, " + IntegerToString(r.g_hoje) + " de acerto" +
          (r.n_r_hoje > 0 ? ", " + NumTxt(r.r_hoje, 2) + " R" : "");
   string acerto = (r.n > 0) ? IntegerToString((int)MathRound(100.0 * r.ganhos / r.n)) + "%" : "-";
   string expR = (r.n_R > 0) ? NumTxt(r.exp_R, 2) + " R" : "-";
   l[2] = "Últimos " + IntegerToString(dias) + " dias: " + IntegerToString(r.n) + " operações, acerto " +
          acerto + ", expectância " + expR;
   l[3] = "Payoff " + (r.payoff > 0.0 ? NumTxt(r.payoff, 2) : "-") + " · drawdown máx. " + NumTxt(r.dd, 2) +
          " · resultado " + NumTxt(r.res, 2);
   l[4] = legenda;
   l[0] = TextoHorarios(hhmm);
   for(int i = 0; i < 5; i++)
   {
      string obj = nome + "_E" + IntegerToString(i);
      if(ObjectFind(0, obj) < 0)
      {
         ObjectCreate(0, obj, OBJ_LABEL, 0, 0, 0);
         ObjectSetInteger(0, obj, OBJPROP_CORNER, CORNER_LEFT_LOWER);
         ObjectSetInteger(0, obj, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
         ObjectSetInteger(0, obj, OBJPROP_XDISTANCE, x);
         ObjectSetInteger(0, obj, OBJPROP_YDISTANCE, y + (4 - i) * 16);
         ObjectSetInteger(0, obj, OBJPROP_COLOR, clrSilver);
         ObjectSetInteger(0, obj, OBJPROP_FONTSIZE, 8);
         ObjectSetString(0, obj, OBJPROP_FONT, "Consolas");
         ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
      }
      ObjectSetString(0, obj, OBJPROP_TEXT, l[i]);
   }
}

void ApagaEstatisticas(const string nome)
{
   if(ObjectFind(0, nome + "_AV") >= 0) ObjectDelete(0, nome + "_AV");
   for(int i = 0; i < 5; i++)
   {
      string obj = nome + "_E" + IntegerToString(i);
      if(ObjectFind(0, obj) >= 0) ObjectDelete(0, obj);
   }
}

//+------------------------------------------------------------------+
//| Atualiza a cada 5 s (não pesa no tick) e desenha; chamada no OnTimer |
//+------------------------------------------------------------------+
void AtualizaEstatisticas(const ulong magic, const string chave, const int dias, const string nome,
                          const int x, const int y, const string legenda, const bool mostrar, const string hhmm)
{
   static datetime s_ult = 0;
   static EstatRes s_r;
   if(!mostrar) { ApagaEstatisticas(nome); return; }
   if(s_ult == 0 || TimeCurrent() - s_ult >= 5)
   {
      CalculaEstatisticas(magic, chave, dias, s_r, hhmm);
      s_ult = TimeCurrent();
   }
   DesenhaEstatisticas(nome, x, y, s_r, legenda, dias, hhmm);
}

//+------------------------------------------------------------------+
//| Item 9 (sem persistência): aviso de inicialização. O robô não      |
//| guarda estado entre reinícios: sobe conservador e mostra o que    |
//| encontrou (posições abertas, modo e linha).                       |
//+------------------------------------------------------------------+
void DesenhaAviso(const string nome, const int x, const int y, const string texto)
{
   string obj = nome + "_AV";
   if(ObjectFind(0, obj) < 0)
   {
      ObjectCreate(0, obj, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, obj, OBJPROP_CORNER, CORNER_LEFT_LOWER);
      ObjectSetInteger(0, obj, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
      ObjectSetInteger(0, obj, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, obj, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(0, obj, OBJPROP_COLOR, clrOrange);
      ObjectSetInteger(0, obj, OBJPROP_FONTSIZE, 8);
      ObjectSetString(0, obj, OBJPROP_FONT, "Consolas");
      ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
   }
   ObjectSetString(0, obj, OBJPROP_TEXT, texto);
}

void AvisoInicio(const string robo, const ulong magic, const string modo,
                 const string nome, const int x, const int y, string &msg)
{
   int n = 0, outros = 0;
   double vol = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetTicket(i) == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC) == magic)
      {
         n++;
         vol += PositionGetDouble(POSITION_VOLUME);
      }
      else outros++;
   }
   string txt = robo + " iniciado em modo conservador: " + modo + ". Posições deste robô abertas: " +
                IntegerToString(n) + (n > 0 ? " (volume " + NumTxt(vol, 2) + ")" : "") +
                ". Posições de outros no símbolo: " + IntegerToString(outros) +
                ". Nada foi restaurado: confira o painel antes de operar.";
   Print(txt);
   Alert(txt);
   msg = txt;
   DesenhaAviso(nome, x, y, "Iniciado em modo conservador · confira o painel");
}

//+------------------------------------------------------------------+
//| Item 4: último candle avaliado, guardado em variável global.      |
//| Ao reiniciar no meio do candle, o robô não reavalia esse candle.  |
//+------------------------------------------------------------------+
datetime LeUltimoCandle(const string chave)
{
   if(!GlobalVariableCheck(chave)) return 0;
   return (datetime)(long)GlobalVariableGet(chave);
}

void GravaUltimoCandle(const string chave, const datetime bar)
{
   GlobalVariableSet(chave, (double)(long)bar);
}

//+------------------------------------------------------------------+
//| Spread: limite fixo em pontos (opcional) e/ou limite em % do ATR  |
//| do candle 1 (fechado). Se os dois estiverem ativos, ambos valem.  |
//+------------------------------------------------------------------+
bool SpreadOkCom(const int h_atr, const double pct_atr, const int max_pts, string &motivo)
{
   double a = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double b = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sp = a - b;
   double sp_pts = (_Point > 0.0) ? sp / _Point : 0.0;

   if(max_pts > 0 && sp_pts > (double)max_pts)
   {
      motivo = "Spread " + DoubleToString(sp_pts, 0) + " pts acima do limite fixo de " +
               IntegerToString(max_pts) + " pts. Operação não enviada.";
      return false;
   }
   if(pct_atr > 0.0)
   {
      if(h_atr == INVALID_HANDLE) { motivo = "Spread: ATR indisponível. Operação não enviada."; return false; }
      double buf[];
      ArraySetAsSeries(buf, true);
      if(CopyBuffer(h_atr, 0, 1, 1, buf) < 1 || buf[0] <= 0.0)
      { motivo = "Spread: ATR indisponível. Operação não enviada."; return false; }
      double lim = buf[0] * pct_atr / 100.0;
      if(sp > lim)
      {
         motivo = "Spread " + DoubleToString(sp_pts, 0) + " pts acima de " + DoubleToString(pct_atr, 0) +
                  "% do ATR (limite " + DoubleToString(lim / _Point, 0) + " pts). Operação não enviada.";
         return false;
      }
   }
   return true;
}

//+------------------------------------------------------------------+
//| Notícias (2.02): calendário econômico do terminal, filtrado pelas |
//| moedas do ativo e pelo grau mínimo. A API entrega o horário no    |
//| horário do servidor; a conversão para Brasília usa ParaBrasilia.  |
//+------------------------------------------------------------------+
struct EvNot
{
   datetime t;      // horário do evento (servidor)
   string   nome;
   string   moeda;
   int      imp;    // 1 baixa, 2 moderada, 3 alta
};

EvNot    g_nots[];
int      g_nn = 0;
datetime g_nots_ult = 0;        // última consulta à API (a cada 60 s)
bool     g_nots_aviso = false;  // já registrou ausência de dados
bool     g_nots_lista = false;  // já registrou a lista inicial no log
datetime g_nots_popup = 0;      // último evento com pop-up

string HoraSrvTxt(const datetime t_srv) { return TimeToString(t_srv, TIME_MINUTES); }
string HoraBrTxt(const datetime t_srv)  { return TimeToString(ParaBrasilia(t_srv), TIME_MINUTES); }

void CarregaNoticias(const int grau_min)
{
   datetime agora = TimeCurrent();
   if(g_nots_ult != 0 && agora - g_nots_ult < 60) return;
   g_nots_ult = agora;
   g_nn = 0;
   if(grau_min <= 0) return;
   if(MQLInfoInteger(MQL_TESTER))
   {
      if(!g_nots_aviso) { Print("Notícias: calendário indisponível no Strategy Tester. Filtro inativo."); g_nots_aviso = true; }
      return;
   }
   string base  = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_BASE);
   string quote = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);
   MqlCalendarValue vals[];
   int n = CalendarValueHistory(vals, agora - 3600, agora + 86400);
   if(n <= 0)
   {
      if(!g_nots_aviso) { Print("Notícias: calendário sem dados (corretora ou conexão). Filtro inativo."); g_nots_aviso = true; }
      return;
   }
   for(int i = 0; i < n; i++)
   {
      MqlCalendarEvent ev;
      if(!CalendarEventById(vals[i].event_id, ev)) continue;
      if((int)ev.importance < grau_min) continue;
      MqlCalendarCountry c;
      if(!CalendarCountryById(ev.country_id, c)) continue;
      if(c.currency != base && c.currency != quote) continue;
      ArrayResize(g_nots, g_nn + 1);
      g_nots[g_nn].t = vals[i].time;
      g_nots[g_nn].nome = ev.name;
      g_nots[g_nn].moeda = c.currency;
      g_nots[g_nn].imp = (int)ev.importance;
      g_nn++;
   }
   if(!g_nots_lista)
   {
      g_nots_lista = true;
      Print("Notícias: ", g_nn, " evento(s) no filtro (grau mínimo ", grau_min, ", moedas ", base, "/", quote, "). Próximos:");
      int k = 0;
      for(int i = 0; i < g_nn && k < 3; i++)
      {
         if(g_nots[i].t < agora) continue;
         Print("  ", g_nots[i].nome, " (", g_nots[i].moeda, ") · servidor ", HoraSrvTxt(g_nots[i].t),
               " · Brasília ", HoraBrTxt(g_nots[i].t));
         k++;
      }
   }
}

// índice do evento mais próximo dentro da janela (±janela_min); -1 se nenhum
int EventoNaJanela(const int janela_min)
{
   datetime agora = TimeCurrent();
   long lim = (long)janela_min * 60;
   int best = -1;
   long bd = 1000000000;
   for(int i = 0; i < g_nn; i++)
   {
      long d = (long)(agora - g_nots[i].t);
      if(d < 0) d = -d;
      if(d <= lim && d < bd) { bd = d; best = i; }
   }
   return best;
}

bool NoticiaBloqueia(const int janela_min, string &motivo)
{
   int i = EventoNaJanela(janela_min);
   if(i < 0) return false;
   motivo = "Trade automático bloqueado: " + g_nots[i].nome + " (" + g_nots[i].moeda + ") às " +
            HoraSrvTxt(g_nots[i].t) + " servidor / " + HoraBrTxt(g_nots[i].t) + " Brasília.";
   return true;
}

void ApagaAlertaNoticia(const string nome)
{
   for(int k = 0; k < 3; k++)
   {
      string obj = nome + "_N" + IntegerToString(k);
      if(ObjectFind(0, obj) >= 0) ObjectDelete(0, obj);
   }
}

// modo: 0 = manual (alerta), 1 = automático (bloqueia), 2 = misto
void AtualizaAlertaNoticia(const string nome, const int x, const int y, const int janela_min,
                           const int modo, const int grau_min)
{
   CarregaNoticias(grau_min);
   int i = EventoNaJanela(janela_min);
   if(i < 0) { ApagaAlertaNoticia(nome); return; }

   datetime agora = TimeCurrent();
   int extras = -1;
   for(int j = 0; j < g_nn; j++)
   {
      long d = (long)(agora - g_nots[j].t);
      if(d < 0) d = -d;
      if(d <= (long)janela_min * 60) extras++;
   }

   if(g_nots_popup != g_nots[i].t)
   {
      g_nots_popup = g_nots[i].t;
      Alert("ALERTA! ", g_nots[i].nome, " (", g_nots[i].moeda, ") às ", HoraSrvTxt(g_nots[i].t),
            " servidor / ", HoraBrTxt(g_nots[i].t), " Brasília.");
   }

   long dt = (long)(g_nots[i].t - agora);
   string quando = (dt >= 0) ? "faltam " + IntegerToString((int)(dt / 60)) + " min"
                             : "há " + IntegerToString((int)((-dt) / 60)) + " min";
   string L[3];
   L[0] = "Alerta! " + g_nots[i].nome + " (" + g_nots[i].moeda + ")" +
          (extras > 0 ? " +" + IntegerToString(extras) + " evento(s)" : "");
   L[1] = HoraSrvTxt(g_nots[i].t) + " servidor (" + HoraBrTxt(g_nots[i].t) + " Brasília) · " + quando;
   string fim = HoraBrTxt(g_nots[i].t + (datetime)janela_min * 60);
   if(modo == 1)      L[2] = "Trades automáticos bloqueados até " + fim + " (Brasília)";
   else if(modo == 0) L[2] = "Trade manual liberado: decisão do operador";
   else               L[2] = "Automático bloqueado até " + fim + " · manual liberado";

   for(int k = 0; k < 3; k++)
   {
      string obj = nome + "_N" + IntegerToString(k);
      if(ObjectFind(0, obj) < 0)
      {
         ObjectCreate(0, obj, OBJ_LABEL, 0, 0, 0);
         ObjectSetInteger(0, obj, OBJPROP_CORNER, CORNER_LEFT_UPPER);
         ObjectSetInteger(0, obj, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);
         ObjectSetInteger(0, obj, OBJPROP_XDISTANCE, x);
         ObjectSetInteger(0, obj, OBJPROP_YDISTANCE, y + k * 16);
         ObjectSetInteger(0, obj, OBJPROP_COLOR, clrRed);
         ObjectSetInteger(0, obj, OBJPROP_FONTSIZE, 8);
         ObjectSetString(0, obj, OBJPROP_FONT, "Consolas");
         ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
      }
      ObjectSetString(0, obj, OBJPROP_TEXT, L[k]);
   }
}

#endif
