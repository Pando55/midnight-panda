CREATE TABLE public.algo_bot_configs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  account_id uuid NOT NULL UNIQUE REFERENCES public.trading_accounts(id) ON DELETE CASCADE,
  symbol text NOT NULL CHECK (char_length(symbol) BETWEEN 1 AND 20),
  timeframe text NOT NULL CHECK (timeframe IN ('M1','M5','M15','M30','H1','H4','D1','W1')),
  strategy text NOT NULL CHECK (strategy IN ('scalping','intraday','swing')),
  cadence_seconds integer NOT NULL DEFAULT 60 CHECK (cadence_seconds BETWEEN 60 AND 3600),
  lot_size numeric NOT NULL DEFAULT 0.01 CHECK (lot_size > 0 AND lot_size <= 50),
  max_positions integer NOT NULL DEFAULT 1 CHECK (max_positions BETWEEN 1 AND 5),
  trailing_stop_pips numeric NOT NULL DEFAULT 0 CHECK (trailing_stop_pips BETWEEN 0 AND 10000),
  enabled boolean NOT NULL DEFAULT false,
  started_at timestamptz,
  last_scan_at timestamptz,
  last_scan_id uuid,
  last_outcome text,
  last_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.algo_bot_configs TO authenticated;
GRANT ALL ON public.algo_bot_configs TO service_role;
ALTER TABLE public.algo_bot_configs ENABLE ROW LEVEL SECURITY;
CREATE POLICY algo_bot_owner_read ON public.algo_bot_configs FOR SELECT TO authenticated USING (auth.uid() = user_id);
CREATE INDEX algo_bot_configs_user_id_idx ON public.algo_bot_configs(user_id);

CREATE TABLE public.practice_accounts (
  user_id uuid PRIMARY KEY,
  balance numeric NOT NULL DEFAULT 10000 CHECK (balance >= 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.practice_accounts TO authenticated;
GRANT ALL ON public.practice_accounts TO service_role;
ALTER TABLE public.practice_accounts ENABLE ROW LEVEL SECURITY;
CREATE POLICY practice_account_owner_all ON public.practice_accounts FOR ALL TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE TABLE public.practice_trades (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  symbol text NOT NULL CHECK (char_length(symbol) BETWEEN 1 AND 20),
  direction text NOT NULL CHECK (direction IN ('BUY','SELL')),
  entry_price numeric NOT NULL CHECK (entry_price > 0),
  stop_loss numeric NOT NULL CHECK (stop_loss > 0),
  exit_price numeric NOT NULL CHECK (exit_price > 0),
  risk_amount numeric NOT NULL CHECK (risk_amount > 0),
  r_multiple numeric NOT NULL,
  simulated_pnl numeric NOT NULL,
  outcome text NOT NULL CHECK (outcome IN ('WIN','LOSS','BREAKEVEN')),
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.practice_trades TO authenticated;
GRANT ALL ON public.practice_trades TO service_role;
ALTER TABLE public.practice_trades ENABLE ROW LEVEL SECURITY;
CREATE POLICY practice_trades_owner_all ON public.practice_trades FOR ALL TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE INDEX practice_trades_user_created_idx ON public.practice_trades(user_id, created_at DESC);

CREATE OR REPLACE FUNCTION public.claim_due_algo_bot(aid uuid)
RETURNS TABLE (
  config_id uuid,
  user_id uuid,
  account_id uuid,
  symbol text,
  timeframe text,
  strategy text,
  cadence_seconds integer,
  lot_size numeric,
  max_positions integer,
  trailing_stop_pips numeric
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE c public.algo_bot_configs%ROWTYPE;
BEGIN
  SELECT cfg.* INTO c
  FROM public.algo_bot_configs cfg
  JOIN public.trading_accounts a ON a.id = cfg.account_id AND a.user_id = cfg.user_id
  JOIN public.user_licenses ul ON ul.user_id = cfg.user_id AND ul.license_key_id = a.authorization_license_id
  JOIN public.license_keys lk ON lk.id = ul.license_key_id
  WHERE cfg.account_id = aid
    AND cfg.enabled
    AND a.is_demo
    AND NOT a.stopped
    AND a.credential_hash IS NOT NULL
    AND a.last_sync_at > now() - interval '15 seconds'
    AND a.selected_symbol = cfg.symbol
    AND a.selected_timeframe = cfg.timeframe
    AND a.authorization_expires_at > now()
    AND ul.is_active
    AND (ul.expires_at IS NULL OR ul.expires_at > now())
    AND lk.is_active
    AND lk.auto_trading_enabled
    AND lk.activated_by_user_id = cfg.user_id
    AND (lk.expires_at IS NULL OR lk.expires_at > now())
    AND (cfg.last_scan_at IS NULL OR cfg.last_scan_at <= now() - make_interval(secs => cfg.cadence_seconds))
  FOR UPDATE OF cfg SKIP LOCKED
  LIMIT 1;
  IF NOT FOUND THEN RETURN; END IF;
  UPDATE public.algo_bot_configs SET last_scan_at = now(), updated_at = now() WHERE id = c.id;
  RETURN QUERY SELECT c.id, c.user_id, c.account_id, c.symbol, c.timeframe, c.strategy, c.cadence_seconds, c.lot_size, c.max_positions, c.trailing_stop_pips;
END;
$$;
REVOKE EXECUTE ON FUNCTION public.claim_due_algo_bot(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_due_algo_bot(uuid) TO service_role;