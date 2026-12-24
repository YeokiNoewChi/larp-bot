-- Larp Bot takeover for Leonida Exchange (an addition; not part of the
-- original mod). The exchange keeps a hidden order-flow number per stock
-- (asset.trend) that pushes the next prices. The autopilot reads it, goes
-- long the strongest risers and short the strongest fallers, and gets out
-- when the push fades. It works with money kept in the exchange (m.cash, in the
-- story save): BuckMe is left alone but for a transfer now and then, never while
-- the phone is out and never above BuckMe's story limit.
--
-- Its orders carry a 44% stop (the order screen only steps in fives), which
-- is how they are told from the player's own; those are never touched.
local Auto = {
    on = false, closing = false,
    lev = 2, budget = 25, -- leverage, and the share of the bank it may hold (%)
    profit = 0, trades = 0, -- cents made or lost, orders closed
    nextAt = 0, state = "idle",
    MOST = 50000000, -- dollars: with this much in the exchange the bot cashes out and rests
}

local MARK = 44 -- the stop that marks an autopilot order
local SLOTS = 10 -- of the exchange's 12 orders; two stay free for the player
local ENTRY = 0.14 -- flow needed to get in
local EXIT = 0.04 -- flow left when it gets out
local EVERY = 6 -- seconds between looks
local MIN_ORDER = 5 -- dollars
local MAX_UNIT = 500000 -- dollars an order
local GAP = 60 -- seconds between two BuckMe transfers
local KEEP = 500 -- dollars always left in BuckMe
local LEVERAGE = { [1] = true, [2] = true, [5] = true, [10] = true }

local function stored(key, default)
    local ok, v = pcall(vise.storage.get, key)
    return if ok and type(v) == "number" then v else default
end

local function keep(key, value)
    pcall(vise.storage.set, key, value)
end

function Auto.load()
    Auto.on = stored("auto_on", 0) == 1
    local lev = stored("auto_lev", 2)
    Auto.lev = if LEVERAGE[lev] then lev else 2
    Auto.budget = math.clamp(stored("auto_budget", 25), 5, 90)
    Auto.profit = stored("auto_profit", 0)
    Auto.trades = stored("auto_trades", 0)
end

local function mine(p)
    return not p.quick and p.stop == MARK and p.take == 0
end

-- The size of one two-second step for this stock, as the exchange works it out.
local function swing(m, a)
    local scale = if a.sector == "Crypto" then 0.00165 else 0.00105 - 0.000115 * a.size
    if m.dividends and a.sector ~= "Crypto" then scale *= 1.25 end -- exchange 1.3 and newer
    return scale * math.sqrt(a.variance)
end

function Auto.count(m)
    local n, margin, pnl = 0, 0, 0
    for _, p in m.positions do
        if mine(p) then
            n += 1
            margin += p.margin
            pnl += m:pnl(p)
        end
    end
    return n, margin, pnl
end

-- Close without a line in the news feed: the bot's own tally reports instead.
local function quiet_close(m, index)
    local p = m.positions[index]
    local margin = p.margin
    local tail = m.headlines[24]
    local before = m.cash
    if not m:close(index, "market_closed", false) then
        return false
    end
    local top = m.headlines[1]
    if top and top.key == "position_result" then
        table.remove(m.headlines, 1)
        local notice = table.find(m.pendingAlerts, top)
        if notice then table.remove(m.pendingAlerts, notice) end
        if tail and #m.headlines == 23 then
            table.insert(m.headlines, tail)
        end
    end
    return true, m.cash - before - margin
end

-- Cents the exchange holds for the player: cash, and every order at its value now.
function Auto.worth(m)
    local total = m.cash
    for _, p in m.positions do total += p.margin + m:pnl(p) end
    return total
end

-- True from the moment the exchange holds MOST until spending has brought it half a percent
-- under. Nothing is taken away: what the last orders made on top stays the player's.
function Auto.rests(app)
    if app.time >= (Auto.lookAt or 0) then
        Auto.lookAt = app.time + 1
        local worth, most = Auto.worth(app.market), Auto.MOST * 100
        if not Auto.topped and worth >= most then
            Auto.topped = true
            Auto.nextAt = 0 -- cash out now, not at the next look
            app.game:alert(string.format("The exchange is full ($%d). Takeover rests until you spend some.", Auto.MOST))
            vise.log(string.format("[LX] autopilot: the exchange holds $%d of $%d; cashing out and resting", math.floor(worth / 100), Auto.MOST))
        elseif Auto.topped and worth < most * 0.995 then
            Auto.topped = false
            vise.log(string.format("[LX] autopilot: the exchange holds $%d of $%d; trading again", math.floor(worth / 100), Auto.MOST))
        end
    end
    return Auto.topped == true
end

-- A story save was loaded: nothing is known of its money yet.
function Auto.reset()
    Auto.moveAt, Auto.full = 0, false
    Auto.topped, Auto.lookAt = false, 0
end

-- What Takeover may work with, in dollars: its share of what BuckMe can hold. Money over
-- BuckMe's limit works too, as it has nowhere else to be.
local function shares(app, bank)
    local m = app.market
    local _, margin = Auto.count(m)
    local held, used = math.floor(m.cash / 100), math.floor(margin / 100)
    local pool = math.floor(math.min(bank + held + used, app.limit) * Auto.budget / 100)
    return pool, held, used
end

-- Dollars that stay in the exchange when others are paid into BuckMe.
function Auto.float(app, bank)
    if not Auto.on then return 0 end
    local pool, _, used = shares(app, bank)
    return math.max(0, pool - used)
end

-- Seldom, and in one sum: fetch working money, or pay what is over into BuckMe.
function Auto.transfer(app, bank)
    local m = app.market
    if app.suspect or app.time < Auto.moveAt or (m.dividends and m.dividends.transfer) then return end
    if vise.gameui.phone.is_open() then
        Auto.moveAt = app.time + 3
        return
    end
    local pool, held, used = shares(app, bank)
    local float = math.max(0, pool - used)
    local least = math.max(MIN_ORDER * SLOTS, math.floor(pool / 10))
    local amount = 0
    if held < float then
        amount = -math.min(float - held, bank - KEEP)
    else
        amount = math.min(held - float, app.limit - bank)
    end
    if math.abs(amount) < least or (held < float and amount >= 0) then
        if held - float >= least and bank >= app.limit and not Auto.full then
            Auto.full = true
            app.game:alert(string.format("BuckMe is full ($%d). Takeover keeps the rest safe in the exchange.", app.limit))
            vise.log(string.format("[LX] autopilot: BuckMe is at its limit $%d; $%d stays in the exchange", app.limit, held))
        end
        return
    end
    Auto.moveAt = app.time + GAP
    local done
    if amount < 0 then
        done = app:trade(-amount, function() return true end, 0)
    else
        done = app:trade(0, function() return true end, amount)
    end
    if done then
        vise.log(string.format("[LX] autopilot: BuckMe %+d, now %d of %d; %d in the exchange, %d in orders",
            amount, app.bankBalance or -1, app.limit, math.floor(app.market.cash / 100), used))
    end
end

-- Orders the exchange itself ends (stop, liquidation, arrest) belong in the tally too.
function Auto.watch(m, risk)
    local list = {}
    for _, p in m.positions do
        if mine(p) then
            local pnl = m:pnl(p)
            if (risk and p.leverage >= 5) or (p.leverage > 1 and pnl <= -p.margin * 0.95) then pnl = -p.margin end
            list[p] = pnl
        end
    end
    return list
end

function Auto.swept(m, list)
    for _, p in m.positions do list[p] = nil end
    local n, sum = 0, 0
    for _, pnl in list do
        n += 1
        sum += pnl
    end
    if n == 0 then return end
    Auto.profit += sum
    Auto.trades += n
    keep("auto_profit", Auto.profit)
    keep("auto_trades", Auto.trades)
    vise.log(string.format("[LX] autopilot: %d stopped out (%+.2f); total %+.2f over %d orders", n, sum / 100, Auto.profit / 100, Auto.trades))
end

function Auto.step(app, risk)
    local m, g = app.market, app.game
    if not (Auto.on or Auto.closing) or app.awaiting or m.wakeMinute then -- (time skipped: prices are catching up)
        return
    end
    local urgent = risk ~= nil
    local rest = Auto.on and Auto.rests(app)
    if not urgent and app.time < Auto.nextAt then
        return
    end
    Auto.nextAt = app.time + EVERY

    local heat = (g.heat or 0) > 0
    local close, held, orders = {}, {}, 0
    for i, p in m.positions do
        if not p.quick then
            orders += 1
        end
        if mine(p) then
            local a = m.symbols[p.ticker]
            -- Dying or being arrested wipes 5x and 10x orders: get those out first.
            if Auto.closing or rest or p.side * a.trend < EXIT or (urgent and p.leverage >= 5) then
                table.insert(close, i)
            else
                held[p.ticker] = true
            end
        end
    end

    local open, unit, lev = {}, 0, Auto.lev
    if Auto.on and not Auto.closing and not urgent then
        if heat and lev > 2 then
            lev = 2 -- wanted: nothing the police can wipe
        end
        local bank = app:balance()
        if bank then
            Auto.transfer(app, bank)
            bank = app.bankBalance or bank
            local _, cash, used = shares(app, bank)
            local all = bank + cash + used
            local stake = math.min(math.floor(all * Auto.budget / 100), cash + used)
            unit = math.min(math.floor(stake / SLOTS), MAX_UNIT)
            local picks = {}
            for _, a in m.assets do
                if not held[a.ticker] and math.abs(a.trend) >= ENTRY then
                    table.insert(picks, { a = a, score = math.abs(a.trend) * swing(m, a) })
                end
            end
            if rest then picks = {} end
            table.sort(picks, function(x, y)
                return x.score > y.score
            end)
            local botNow = 0
            for _ in held do
                botNow += 1
            end
            local room = math.min(SLOTS - botNow, 12 - (orders - #close))
            local spend = math.min(stake - used, cash) -- what the budget still allows
            for _, pick in picks do
                if #open >= room or unit < MIN_ORDER or unit * (#open + 1) > spend then
                    break
                end
                table.insert(open, pick.a)
            end
        end
    end

    if #close == 0 and #open == 0 then
        if Auto.closing then
            Auto.closing = false
            Auto.state = "idle"
        end
        return
    end

    local gained, closed = 0, 0
    local done = app:internal(function()
        gained, closed = 0, 0
        for k = #close, 1, -1 do -- highest index first, so the others keep their place
            local ok, pnl = quiet_close(m, close[k])
            if not ok then
                return false
            end
            gained += pnl
            closed += 1
        end
        for _, a in open do
            if not m:open(a.ticker, if a.trend > 0 then 1 else -1, unit * 100, lev, MARK, 0) then
                return false
            end
        end
        return true
    end)
    if done then
        app.orderRow = math.min(app.orderRow, 8 + #m.positions + #m.alerts)
        if closed > 0 then
            Auto.profit += gained
            Auto.trades += closed
            keep("auto_profit", Auto.profit)
            keep("auto_trades", Auto.trades)
        end
        Auto.state = if rest then "resting" else "trading"
        if #open > 0 or closed > 0 then
            vise.log(string.format("[LX] autopilot: closed %d (%+.2f), opened %d at $%d x%d; total %+.2f over %d orders",
                closed, gained / 100, #open, unit, lev, Auto.profit / 100, Auto.trades))
        end
    else
        -- The save said no (the exchange shows why). Leave it a while.
        Auto.nextAt = app.time + 15
        Auto.state = "waiting"
        if not Auto.warned then
            Auto.warned = true
            vise.log("[LX] autopilot: the exchange refused a trade (save not ready); trying again later")
        end
    end
end

-- What Larp Bot asks for: plain numbers and words only.
function Auto.status(app)
    local m = app.market
    local n, margin, pnl = Auto.count(m)
    local bank = if app.awaiting then nil else app.game:bank(0)
    return {
        total = if app.awaiting then nil else math.floor(Auto.worth(m) / 100), max = Auto.MOST,
        on = Auto.on, closing = Auto.closing, lev = Auto.lev, budget = Auto.budget,
        saved = math.floor(m.cash / 100), limit = app.limit or 0,
        open = n, held = math.floor(margin / 100), floating = math.floor(pnl / 100),
        profit = math.floor(Auto.profit / 100), trades = Auto.trades,
        ready = bank ~= nil and not app.bankFault, bank = bank or -1, state = Auto.state,
    }
end

function Auto.command(app, what, lev, budget)
    if what == "on" then
        if LEVERAGE[lev] then
            Auto.lev = lev
        end
        if type(budget) == "number" then
            Auto.budget = math.clamp(math.floor(budget), 5, 90)
        end
        Auto.on, Auto.closing, Auto.warned = true, false, false
        Auto.nextAt = 0
        keep("auto_on", 1)
        keep("auto_lev", Auto.lev)
        keep("auto_budget", Auto.budget)
        vise.log(string.format("[LX] autopilot on: x%d, %d%% of the bank", Auto.lev, Auto.budget))
    elseif what == "off" then
        Auto.on, Auto.closing = false, true -- cash out on the next look
        Auto.nextAt = 0
        keep("auto_on", 0)
        vise.log("[LX] autopilot off: cashing out its orders")
    end
    return Auto.status(app)
end

return Auto
