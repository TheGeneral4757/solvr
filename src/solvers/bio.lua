-- bio solvers and cards. Run with the bank: lua5.1 test/bank.lua
local C = req("core")
local G = "Bio"

---------------------------------------------------------------- Punnett square
local STOP = { punnett = 1, square = 1, cross = 1, probability = 1, chance = 1, odds = 1, percent = 1, of = 1, that = 1, the = 1,
  a = 1, an = 1, offspring = 1, child = 1, will = 1, be = 1, is = 1, being = 1, what = 1, ["what's"] = 1, are = 1 }
local KEY = { punnett = 1, square = 1, cross = 1 }

local function norm(a, b) if a:match("%l") and b:match("%u") then return b, a end return a, b end
local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end

-- "Aa" / "AaBb" -> { genes = {"a","b"}, al = { a = {"A","a"}, ... } }
local function pAuto(s)
  if #s ~= 2 and #s ~= 4 then return end
  local P = { genes = {}, al = {}, text = s }
  for i = 1, #s, 2 do
    local a, b = s:sub(i, i), s:sub(i + 1, i + 1)
    local l = a:lower()
    if not a:match("%a") or l ~= b:lower() or l == "x" or P.al[l] then return end
    P.genes[#P.genes + 1] = l
    local u, v = norm(a, b)
    P.al[l] = { u, v }
  end
  return P
end
-- "XAXa" (xx) / "XAY"
local function pSex(s)
  local a, b = s:match("^X(%a)X(%a)$")
  if a and a:lower() == b:lower() and not a:find("[XxYy]") then
    local u, v = norm(a, b)
    return { sex = true, xx = true, al = { u, v }, L = a:lower(), text = "X" .. u .. "X" .. v }
  end
  a = s:match("^X(%a)Y$")
  if a and not a:find("[XxYy]") then return { sex = true, al = { a, "Y" }, L = a:lower(), text = "X" .. a .. "Y" } end
end
local function parse(s) return pAuto(s) or pSex(s) end

local function same(P, Q)
  if P.sex ~= Q.sex then return false end
  if P.sex then return P.L == Q.L end
  if #P.genes ~= #Q.genes then return false end
  for _, g in ipairs(P.genes) do if not Q.al[g] then return false end end
  return true
end

local function try(toks, from, to) return parse(table.concat(toks, "", from, to)) end

-- Reads "Aa x Aa", "punnett AaBb AaBb", "cross XAXa x XAY", "Aa x Aa aa" (last bit = what to find).
local function read(raw)
  local s = raw:gsub("%^", ""):gsub("\195\151", " | "):gsub("[,;?]", " ")
  local toks, bar, key = {}, nil, false
  for w in s:gmatch("%S+") do
    local l = w:lower()
    if (w == "x" or w == "|" or l == "and" or l == "with") and not bar and #toks > 0 then bar = #toks
    elseif STOP[l] or l:find("^incomplete") or l:find("^codomin") or l:find("^dominance") then if KEY[l] then key = true end
    else toks[#toks + 1] = w end
  end
  local P1, P2, k2
  local function second(from)
    for k = #toks, from, -1 do
      local P = try(toks, from, k)
      if P then return P, k end
    end
  end
  if bar then
    P1 = try(toks, 1, bar)
    if P1 then P2, k2 = second(bar + 1) end
  else
    for k = 1, #toks - 1 do
      P1 = try(toks, 1, k)
      if P1 then P2, k2 = second(k + 1); if P2 then break end end
    end
  end
  if not (P1 and P2 and same(P1, P2)) then return nil end
  if P1.sex and P1.xx == P2.xx then return nil end
  local up = false
  for _, P in ipairs({ P1, P2 }) do if P.text:find("%u") and not P.sex then up = true end end
  if not (key or up or P1.sex) then return nil end
  local r = { P1 = P1, P2 = P2, key = key }
  local low = raw:lower()
  r.mode = (not P1.sex and #P1.genes == 1) and (low:find("incomplete") and "incomplete" or low:find("codomin") and "codominant") or nil
  if k2 < #toks then
    if k2 + 1 < #toks then return r, "ask for one genotype, or dominant or recessive" end
    r.q = toks[#toks]
  end
  return r
end

local function gametes(P)
  if P.sex then
    if P.xx then return { { "X" .. P.al[1] }, { "X" .. P.al[2] } } end
    return { { "X" .. P.al[1] }, { "Y" } }
  end
  local out = { {} }
  for _, g in ipairs(P.genes) do
    local nx = {}
    for _, o in ipairs(out) do
      for i = 1, 2 do
        local c = {}
        for j, v in ipairs(o) do c[j] = v end
        c[#c + 1] = P.al[g][i]
        nx[#nx + 1] = c
      end
    end
    out = nx
  end
  return out
end
local function gtext(g) return table.concat(g) end

-- one box: genotype key + sort, phenotype key + sort
local function cell(r, g1, g2)
  local P1 = r.P1
  if P1.sex then
    local m, f = P1.xx and g1 or g2, P1.xx and g2 or g1
    local a = m[1]:sub(2)
    if f[1] == "Y" then
      local d = a:match("%u") and 0 or 1
      return "X" .. a .. "Y", "1" .. d, "male " .. (d == 0 and "dominant" or "recessive"), "1" .. d
    end
    local u, v = norm(a, f[1]:sub(2))
    local n = (u:match("%u") and 1 or 0) + (v:match("%u") and 1 or 0)
    return "X" .. u .. "X" .. v, "0" .. (2 - n), "female " .. (n > 0 and "dominant" or "recessive"), "0" .. (n > 0 and 0 or 1)
  end
  local gk, gs, pk, ps = "", "", "", ""
  for j, g in ipairs(P1.genes) do
    local u, v = norm(g1[j], g2[j])
    local n = (u:match("%u") and 1 or 0) + (v:match("%u") and 1 or 0)
    gk, gs = gk .. u .. v, gs .. (2 - n)
    if #P1.genes == 1 then
      if r.mode then
        pk = n == 2 and "dominant" or n == 0 and "recessive" or (r.mode == "incomplete" and "blend" or "both")
        ps = tostring(2 - n)
      else pk, ps = n > 0 and "dominant" or "recessive", n > 0 and "0" or "1" end
    else
      pk = pk .. (n > 0 and (u .. "_") or (u .. v))
      ps = ps .. (n > 0 and "0" or "1")
    end
  end
  return gk, gs, pk, ps
end

local function tally(map, order, k, s)
  if not map[k] then map[k] = { n = 0, s = s }; order[#order + 1] = k end
  map[k].n = map[k].n + 1
end
local function sorted(map, order)
  table.sort(order, function(a, b) return map[a].s < map[b].s end)
  return order
end
local function ratio(map, order, keys)
  local g = 0
  for _, k in ipairs(order) do if not keys or keys[k] then g = gcd(g, map[k].n) end end
  local t = {}
  for _, k in ipairs(order) do if not keys or keys[k] then t[#t + 1] = string.format("%d", map[k].n / g) .. " " .. k end end
  if #t == 1 then return "all " .. t[1]:gsub("^%d+ ", "") end
  return table.concat(t, " : ")
end
local function pct(n, t) return string.format("%.4g", n / t * 100) .. "%" end

-- counts for every box; used by solve and the tests
local function build(r)
  local g1, g2 = gametes(r.P1), gametes(r.P2)
  local b = { g1 = g1, g2 = g2, G = {}, Go = {}, P = {}, Po = {}, rows = {}, total = #g1 * #g2 }
  for i, a in ipairs(g1) do
    local row = { gtext(a) }
    for _, c in ipairs(g2) do
      local gk, gs, pk, ps = cell(r, a, c)
      tally(b.G, b.Go, gk, gs); tally(b.P, b.Po, pk, ps)
      row[#row + 1] = gk
    end
    b.rows[i] = row
  end
  sorted(b.G, b.Go); sorted(b.P, b.Po)
  return b
end

local function phenoText(r, b)
  if not r.P1.sex then return ratio(b.P, b.Po) end
  local out = {}
  for _, sx in ipairs({ "female", "male" }) do
    local keys, cnt = {}, 0
    for _, k in ipairs(b.Po) do if k:find("^" .. sx) then keys[k] = true; cnt = cnt + 1 end end
    if cnt > 0 then
      local t = ratio(b.P, b.Po, keys):gsub(sx .. " ", "")
      out[#out + 1] = sx .. ": " .. t
    end
  end
  return table.concat(out, "; ")
end

local function queryCount(r, b, q)
  local l = q:lower()
  if l == "dominant" or l == "recessive" or l == "male" or l == "female" or l == "blend" or l == "both" then
    if not r.P1.sex and #r.P1.genes > 1 then error("name a genotype for a two-gene cross, like aabb", 0) end
    local n = 0
    for k, v in pairs(b.P) do
      if k == l or (r.P1.sex and k:find(l)) then n = n + v.n end
    end
    return n, l
  end
  local Q = parse(q)
  if not Q or not same(r.P1, Q) then error("'" .. q .. "' is not a genotype of these genes", 0) end
  local key
  if Q.sex then key = Q.text
  else
    key = ""
    for _, g in ipairs(r.P1.genes) do key = key .. Q.al[g][1] .. Q.al[g][2] end
  end
  return b.G[key] and b.G[key].n or 0, key
end

C.add {
  id = "punnett", verbs = { "Find", "Evaluate" }, group = G, name = "Punnett square",
  example = "Aa x Aa",
  form = { fields = { { k = "a", label = "Parent 1", kind = "expr", hint = "like Aa, AaBb or XAXa" },
    { k = "b", label = "Parent 2", kind = "expr", hint = "like Aa, AaBb or XAY" },
    { k = "q", label = "Chance of (optional)", kind = "expr", optional = true, hint = "like aa, or recessive" } },
    build = function(v) return "punnett " .. v.a .. " x " .. v.b .. ((v.q and v.q ~= "") and (" " .. v.q) or "") end,
    fill = function(ctx)
      local r = read(ctx.raw)
      return r and { a = r.P1.text, b = r.P2.text, q = r.q } end },
  formula = { "Gamete: one allele of each gene", "Two genes: FOIL (first, outer, inner, last)", "Each box: one gamete from each parent",
    "Chance = boxes you want / all boxes", "Aa x Aa: 1 AA : 2 Aa : 1 aa, 3 dominant : 1 recessive",
    "AaBb x AaBb: 9 : 3 : 3 : 1", "Sex-linked: dad passes Y to sons, X to daughters" },
  teach = { spot = "Two parent genotypes like Aa x Aa (x means cross), or XAXa x XAY for a sex-linked gene.",
    plan = { "Write each parent's gametes.", "Fill the square: one gamete from each parent.", "Count genotypes, then phenotypes.", "Chance = boxes you want over all boxes." },
    warn = { "Capital is dominant: AA and Aa look the same.", "Sex-linked genes ride on X: sons have just one X (from mom)." } },
  detect = function(ctx) if read(ctx.raw) then return 150 end end,
  solve = function(ctx)
    local r, why = read(ctx.raw)
    if not r then error("type a cross like Aa x Aa, AaBb x AaBb or XAXa x XAY", 0) end
    if why then error(why, 0) end
    local P1, P2 = r.P1, r.P2
    local b = build(r)
    local st = C.steps()
    C.sec(st, "Parents")
    if P1.sex then
      local m, f = P1.xx and P1 or P2, P1.xx and P2 or P1
      C.step(st, "Mother (XX) and father (XY)", "mother " .. m.text .. ", father " .. f.text, "The gene is on the X chromosome. Dad's Y has no copy.")
    else
      C.step(st, "Parents", P1.text .. " x " .. P2.text, "Each letter is an allele. Capital = dominant.")
    end
    if r.mode then C.step(st, r.mode == "incomplete" and "Incomplete dominance" or "Codominance", r.mode == "incomplete" and "Aa is a blend" or "Aa shows both traits",
      "The heterozygote looks different from both parents' pure types.") end
    C.sec(st, "Gametes")
    for _, e in ipairs({ { P1, b.g1 }, { P2, b.g2 } }) do
      local t = {}
      for i, g in ipairs(e[2]) do t[i] = gtext(g) end
      C.step(st, "Gametes of " .. e[1].text, e[1].text .. ": " .. table.concat(t, ", "),
        (not e[1].sex and #e[1].genes == 2) and "FOIL: first with first, outer, inner, last." or "Each gamete gets one allele of each gene.")
    end
    C.sec(st, "Square")
    local head = { "" }
    for _, g in ipairs(b.g2) do head[#head + 1] = gtext(g) end
    C.step(st, "Fill the square: one gamete from each parent", "").grid = { head = head, rows = b.rows, rules = { [0] = true } }
    C.sec(st, "Ratios")
    local gr = ratio(b.G, b.Go)
    local gp = {}
    for _, k in ipairs(b.Go) do gp[#gp + 1] = k .. " " .. pct(b.G[k].n, b.total) end
    C.step(st, "Genotype ratio", gr, "Count each genotype in the " .. b.total .. " boxes.")
    C.step(st, "Percent of offspring", table.concat(gp, ", "), "Boxes of that genotype / " .. b.total .. ".")
    local pr = phenoText(r, b)
    C.step(st, "Phenotype ratio", pr, (not P1.sex and #P1.genes == 2) and "A_ means at least one capital A. The look depends on the dominant allele."
      or "Dominant shows with at least one capital allele.").key = not r.q
    local out = (#b.Go > 4 and not P1.sex) and pr or (gr .. "; " .. pr)
    if r.q then
      local n, what = queryCount(r, b, r.q)
      local g = gcd(n, b.total)
      local fr = n == 0 and "0" or (string.format("%d/%d", n / g, b.total / g))
      C.sec(st, "Chance")
      C.step(st, "Boxes that are " .. what, n .. " of " .. b.total, "Count them in the square.")
      out = "chance of " .. what .. " = " .. fr .. " = " .. pct(n, b.total)
      C.step(st, "Chance", out, "Boxes you want / all boxes.").key = true
    end
    return C.one("Punnett square", nil, out, st)
  end,
  cross = function(raw) -- tests: counts of every box
    local r = read(raw)
    if not r then return nil end
    local b = build(r)
    local g, p = {}, {}
    for k, v in pairs(b.G) do g[k] = v.n end
    for k, v in pairs(b.P) do p[k] = v.n end
    return g, p, b.total
  end,
}

---------------------------------------------------------------- cards
C.card { id = "card-organelles", group = G, name = "Organelles", body = [[
# Organelles
Part of a cell with a job. Think "little organs".

## In plant and animal cells
- **Nucleus**: holds the DNA, the cell's control center.
- **Nucleolus**: inside the nucleus, builds ribosomes.
- **Ribosome**: builds proteins. Free or on rough ER.
- **Rough ER**: ribosomes on it, makes and folds proteins.
- **Smooth ER**: makes lipids, breaks down toxins.
- **Golgi apparatus**: sorts, packs and ships proteins.
- **Mitochondria**: cellular respiration, makes ATP. The powerhouse.
- **Cell membrane**: controls what goes in and out.
- **Cytoplasm**: jelly that fills the cell.
- **Vesicle**: small bubble that carries cargo.

## Plant only
- **Cell wall**: stiff outer layer (cellulose), support.
- **Chloroplast**: photosynthesis, makes sugar. Has chlorophyll.
- **Large central vacuole**: stores water, keeps the cell firm.

## Mostly animal
- **Lysosome**: digests waste and old parts.
- **Centrioles**: help pull chromosomes apart in division.
- Small vacuoles only.

## Quick tricks
- Both have mitochondria. Only plants have chloroplasts.
- Protein path: nucleus (DNA) -> ribosome -> rough ER -> Golgi -> out.
]] }

C.card { id = "card-cell-types", group = G, name = "Cell types", body = [[
# Cell types

## Prokaryote vs eukaryote
- **Prokaryote**: no nucleus, DNA floats in the nucleoid. No membrane organelles. Small. Bacteria and archaea.
- **Eukaryote**: DNA in a nucleus, membrane organelles. Bigger. Animals, plants, fungi, protists.
- Both have: cell membrane, ribosomes, DNA, cytoplasm.
- Prokaryote DNA is one circle. Eukaryote DNA is linear chromosomes.

## Plant vs animal
- Cell wall: plant yes, animal no.
- Chloroplasts: plant yes, animal no.
- Central vacuole: plant big, animal small or none.
- Shape: plant fixed and boxy, animal round or flexible.
- Lysosomes and centrioles: mostly animal.
- Both: nucleus, mitochondria, ER, Golgi, ribosomes.

## Where fungi fit
- Eukaryote with a cell wall (chitin). No chloroplasts.
]] }

C.card { id = "card-mitosis", group = G, name = "Mitosis stages", body = [[
# Mitosis
One cell makes 2 identical cells. Used for growth and repair. Diploid stays diploid.

## Cell cycle
- **Interphase**: G1 grow, S copy DNA, G2 get ready. Most of the cycle.
- **M phase**: mitosis, then cytokinesis.

## Stages (PMAT)
1. **Prophase**: chromosomes coil and show up (two sister chromatids). Nuclear envelope breaks down. Spindle forms.
2. **Metaphase**: chromosomes line up in the middle.
3. **Anaphase**: sister chromatids pull apart to opposite ends.
4. **Telophase**: two nuclei form. Chromosomes uncoil.
5. **Cytokinesis**: the cytoplasm splits. Animals pinch in (cleavage furrow). Plants build a cell plate.

## Facts
- Result: 2 cells, same DNA as the parent, same chromosome number.
- Human body cell: 46 chromosomes before and after.
- Cancer is mitosis out of control.
]] }

C.card { id = "card-meiosis", group = G, name = "Meiosis stages", body = [[
# Meiosis
One cell makes 4 different cells with half the chromosomes. Makes gametes (sperm, egg). Diploid (2n) to haploid (n).

## Meiosis I (pairs split)
- **Prophase I**: homologous chromosomes pair up. **Crossing over**: they swap pieces.
- **Metaphase I**: pairs line up. Each pair faces either way (independent assortment).
- **Anaphase I**: homologs pulled apart. Sister chromatids stay together.
- **Telophase I**: 2 cells, each haploid.

## Meiosis II (like mitosis)
- **Prophase II**, **Metaphase II**: chromosomes line up singly.
- **Anaphase II**: sister chromatids pull apart.
- **Telophase II**: 4 haploid cells.

## Why it matters
- Gametes get half the chromosomes, so fertilization restores 2n.
- Crossing over and independent assortment mix genes. No two gametes are alike.
- Human: 46 chromosomes becomes 23 in each gamete.
- Mistakes (nondisjunction) give extra or missing chromosomes, like Down syndrome (3 copies of chromosome 21).
]] }

C.card { id = "card-mitosis-meiosis", group = G, name = "Mitosis vs meiosis", body = [[
# Mitosis vs meiosis

## Mitosis
- Purpose: growth, repair, asexual reproduction.
- Divisions: 1.
- Cells made: 2.
- Chromosomes: same as parent (2n to 2n).
- Cells are identical to the parent.
- No crossing over.
- Happens in body cells.

## Meiosis
- Purpose: make gametes for sexual reproduction.
- Divisions: 2.
- Cells made: 4.
- Chromosomes: half (2n to n).
- Cells are all different.
- Crossing over in prophase I.
- Happens in the ovaries and testes.

## Same in both
- DNA copies once, before division.
- Same stage names (prophase, metaphase, anaphase, telophase).
- Spindle fibers move the chromosomes.
]] }

C.card { id = "card-photosynthesis", group = G, name = "Photosynthesis", body = [[
# Photosynthesis
Plants, algae and some bacteria turn light energy into sugar.

## Equation
6 CO2 + 6 H2O + light -> C6H12O6 + 6 O2
- Needs: carbon dioxide, water, light.
- Makes: glucose (sugar) and oxygen.

## Where
- Chloroplast. Chlorophyll (green) absorbs light.
- **Thylakoids** (stacked in grana): light reactions.
- **Stroma** (fluid around): Calvin cycle.

## Light reactions
- Need light.
- Water is split. Oxygen is released.
- Make ATP and NADPH (energy carriers).

## Calvin cycle
- Needs no light directly, uses the ATP and NADPH.
- CO2 is attached to a sugar (enzyme rubisco), this is carbon fixation.
- Builds G3P, which becomes glucose.
- ADP and NADP+ go back to the light reactions.

## Facts
- Plants take in CO2 through stomata.
- Photosynthesis stores energy. Respiration releases it.
]] }

C.card { id = "card-respiration", group = G, name = "Cellular respiration", body = [[
# Cellular respiration
Cells break down glucose to make ATP.

## Equation
C6H12O6 + 6 O2 -> 6 CO2 + 6 H2O + ATP
(opposite of photosynthesis)

## Steps
1. **Glycolysis** (cytoplasm, no oxygen): glucose becomes 2 pyruvate. Net 2 ATP, 2 NADH.
2. **Pyruvate oxidation** (mitochondria): makes acetyl CoA, 2 CO2, 2 NADH.
3. **Krebs cycle** (matrix): makes 2 ATP, 6 NADH, 2 FADH2, 4 CO2 per glucose.
4. **Electron transport chain** (inner membrane): NADH and FADH2 pass electrons, oxygen takes them and makes water. About 26 to 28 ATP.

## ATP count
- Total about 30 to 32 ATP per glucose (older books say 36 to 38).
- Aerobic means with oxygen. Most ATP comes from the electron transport chain.

## Fermentation (no oxygen)
- Only glycolysis runs: 2 ATP.
- **Lactic acid**: muscles. Pyruvate becomes lactate.
- **Alcohol**: yeast. Pyruvate becomes ethanol and CO2.
- Refills NAD+ so glycolysis can keep going.
]] }

C.card { id = "card-dna-protein", group = G, name = "DNA and protein synthesis", body = [[
# DNA and protein synthesis

## DNA structure
- Double helix. Sugar (deoxyribose), phosphate, base.
- Bases: A-T and G-C. Pairs held by hydrogen bonds.
- RNA: single strand, sugar ribose, **U** instead of T.

## Replication
- Before cell division. Happens in S phase.
- Helicase unzips. DNA polymerase adds matching bases.
- Semiconservative: each new DNA has one old strand and one new.

## Transcription (nucleus)
- DNA to mRNA. RNA polymerase copies one strand.
- DNA TACGGT makes mRNA AUGCCA.

## Translation (ribosome)
- mRNA to protein.
- Read in **codons** (3 bases). Each codon calls for one amino acid.
- tRNA brings the amino acid. The anticodon pairs with the codon.
- Start: AUG (Met). Stop: UAA, UAG, UGA.
- Examples: AUG Met, UUU Phe, GGC Gly, GCU Ala.

## Flow
DNA -> mRNA -> protein

## Mutations
- Point mutation (one base changed), insertion or deletion (frameshift).
- Can be silent, harmful or helpful.
]] }

C.card { id = "card-body-support", group = G, name = "Body systems: move and protect", body = [[
# Body systems: move and protect

- **Skeletal**: bones, joints, cartilage. Support, protect organs, make blood cells (marrow), store calcium.
- **Muscular**: skeletal, smooth and cardiac muscle. Move the body and organs. Muscles pull, bones are levers.
- **Integumentary**: skin, hair, nails, glands. Barrier, temperature control, feeling touch.
- **Nervous**: brain, spinal cord, nerves. Fast signals, senses, control. Neuron is the cell.
- **Endocrine**: glands (pituitary, thyroid, adrenal, pancreas) release hormones. Slow, long-lasting control.
- **Immune and lymphatic**: white blood cells, lymph nodes, spleen. Fight germs, drain fluid.

## Remember
- Nervous is fast and short. Endocrine is slow and long.
- Muscles only pull, so they work in pairs (biceps and triceps).
]] }

C.card { id = "card-body-flow", group = G, name = "Body systems: flow and fuel", body = [[
# Body systems: flow and fuel

- **Circulatory**: heart, blood vessels, blood. Carries oxygen, nutrients and waste. Arteries away from the heart, veins back.
- **Respiratory**: nose, trachea, bronchi, lungs (alveoli). Takes in O2, gives out CO2. Gas swap is in the alveoli.
- **Digestive**: mouth, esophagus, stomach, small intestine, large intestine, liver, pancreas. Break down food and absorb nutrients (small intestine). Large intestine takes water.
- **Excretory (urinary)**: kidneys, ureters, bladder, urethra. Filter blood, make urine, balance water and salts.
- **Reproductive**: testes and ovaries make gametes. Uterus holds the baby.

## Remember
- Heart: 4 chambers, right side to lungs, left side to body.
- Blood path: heart, lungs, heart, body, back.
]] }

C.card { id = "card-taxonomy", group = G, name = "Taxonomy", body = [[
# Taxonomy
Sorting living things into groups.

## Three domains
- **Bacteria**: prokaryotes.
- **Archaea**: prokaryotes, often in harsh places.
- **Eukarya**: eukaryotes.

## Kingdoms
- Bacteria, Archaea.
- Protista (mostly single-celled eukaryotes).
- Fungi (cell wall, absorb food).
- Plantae (photosynthesis).
- Animalia (eat food, no cell wall).

## 8 ranks (big to small)
Domain, Kingdom, Phylum, Class, Order, Family, Genus, Species
- Mnemonic: **D**ear **K**ing **P**hilip **C**ame **O**ver **F**or **G**ood **S**oup.
- Big group has many different kinds. Species is the smallest.

## Binomial naming (Linnaeus)
- Two names: Genus species, like Homo sapiens (italic when typed).
- Genus is capitalized, species is lower case. Written in italics or underlined.
- Same genus means close relatives.
- A **species** can breed and make fertile young.
]] }

C.card { id = "card-genetics", group = G, name = "Genetics terms", body = [[
# Genetics terms
Practice crosses: [Punnett square](solvr:punnett)

- **Gene**: a section of DNA for a trait.
- **Allele**: a version of a gene (A or a).
- **Dominant**: shows if one copy is there (capital).
- **Recessive**: shows only with two copies (lower case).
- **Genotype**: the letters (Aa).
- **Phenotype**: how it looks.
- **Homozygous**: two same alleles (AA or aa).
- **Heterozygous**: two different alleles (Aa), also a hybrid.
- **Carrier**: Aa for a harmful recessive. Looks normal.
- **P, F1, F2**: parents, children, grandchildren.
- **Test cross**: unknown dominant x aa. Any aa kids show the unknown is Aa.

## Patterns
- **Incomplete dominance**: Aa is a blend (red x white gives pink).
- **Codominance**: Aa shows both (AB blood type).
- **Sex-linked**: gene on the X. Males (XY) show it more.
- **Polygenic**: many genes make one trait (height, skin color).
- Blood types: A, B, AB, O. Alleles IA, IB, i.

## Mendel
- Law of segregation: alleles separate into gametes.
- Law of independent assortment: genes sort on their own.
- Monohybrid Aa x Aa: 3 dominant : 1 recessive.
- Dihybrid AaBb x AaBb: 9 : 3 : 3 : 1.
]] }

C.card { id = "card-ecology", group = G, name = "Ecology terms", body = [[
# Ecology terms

## Levels
Organism, population, community, ecosystem, biome, biosphere.
- **Population**: one species in one place.
- **Community**: all the populations there.
- **Ecosystem**: community plus the nonliving parts.
- **Biotic**: living. **Abiotic**: nonliving (sun, water, soil).

## Energy flow
- **Producer**: makes its own food (plants, algae).
- **Consumer**: eats others. Herbivore, carnivore, omnivore.
- **Decomposer**: breaks down dead things (fungi, bacteria).
- **Food chain**: one path of eating. **Food web**: many chains linked.
- **Trophic levels**: producer, primary consumer, secondary, tertiary.
- **10 percent rule**: only about 10 percent of energy passes up each level.

## Relationships
- **Niche**: an organism's role and home.
- **Competition**: both lose a bit.
- **Predation**: one eats the other.
- **Mutualism**: both gain. **Commensalism**: one gains, one unharmed. **Parasitism**: one gains, one harmed.

## Populations
- **Carrying capacity**: most the habitat can support.
- **Limiting factor**: food, water, space, disease.
- Cycles: carbon, nitrogen, water.
- **Succession**: a community changes over time.
]] }

C.card { id = "card-vocab-1", group = G, name = "Bio vocab A-C", body = [[
# Bio vocab A-C
- **Active transport**: moves molecules uphill, uses ATP.
- **Adaptation**: trait that helps survival.
- **Allele**: version of a gene.
- **Amino acid**: unit of proteins.
- **Anaphase**: chromatids pull apart.
- **ATP**: the cell's energy currency.
- **Autotroph**: makes its own food.
- **Bacteria**: prokaryotes with no nucleus.
- **Biome**: large region with one climate (desert, tundra).
- **Carbohydrate**: sugars and starches, quick energy.
- **Catalyst**: speeds up a reaction, not used up.
- **Cell membrane**: outer boundary, controls traffic.
- **Cell wall**: rigid outer layer in plants.
- **Chlorophyll**: green pigment that catches light.
- **Chromosome**: coiled DNA with genes.
- **Cytokinesis**: the cytoplasm divides.
- **Cytoplasm**: jelly inside the cell.
- **Codon**: 3 mRNA bases for 1 amino acid.
- **Concentration gradient**: high to low difference.
- **Consumer**: eats other organisms.
]] }

C.card { id = "card-vocab-2", group = G, name = "Bio vocab D-J", body = [[
# Bio vocab D-J
- **Decomposer**: breaks down dead matter.
- **Diffusion**: spread from high to low concentration, no energy.
- **Diploid (2n)**: two sets of chromosomes.
- **DNA**: molecule that stores genes.
- **Dominant**: allele that shows over a recessive.
- **Ecosystem**: living and nonliving things together.
- **Enzyme**: protein that speeds up a reaction. Fits its substrate.
- **Eukaryote**: cell with a nucleus.
- **Evolution**: change in a population over time.
- **Fermentation**: makes ATP without oxygen.
- **Fertilization**: sperm and egg join.
- **Gamete**: sex cell (sperm, egg), haploid.
- **Gene**: DNA for a trait.
- **Genotype**: the alleles an organism has.
- **Glucose**: the main sugar, C6H12O6.
- **Haploid (n)**: one set of chromosomes.
- **Heterozygous**: two different alleles.
- **Homeostasis**: keeping the inside steady.
- **Homozygous**: two same alleles.
- **Hormone**: chemical messenger from a gland.
- **Hypothesis**: testable explanation.
- **Hypertonic / hypotonic / isotonic**: more / less / equal solute outside the cell.
]] }

C.card { id = "card-vocab-3", group = G, name = "Bio vocab L-P", body = [[
# Bio vocab L-P
- **Lipid**: fats, oils, waxes. Store energy, make membranes.
- **Meiosis**: makes 4 haploid gametes.
- **Metabolism**: all the cell's chemical reactions.
- **Mitochondria**: makes ATP.
- **Mitosis**: makes 2 identical body cells.
- **Mutation**: change in DNA.
- **Natural selection**: fit individuals survive and breed more.
- **Nucleic acid**: DNA and RNA.
- **Nucleus**: holds DNA.
- **Organelle**: cell part with a job.
- **Osmosis**: water moving across a membrane.
- **Passive transport**: no energy needed.
- **pH**: acid scale, 0 to 14. 7 is neutral.
- **Phenotype**: the visible trait.
- **Photosynthesis**: light, CO2 and water make sugar and O2.
- **Population**: one species in an area.
- **Prokaryote**: cell with no nucleus.
- **Protein**: chain of amino acids. Enzymes, structure.
- **Producer**: makes food from light or chemicals.
]] }

C.card { id = "card-vocab-4", group = G, name = "Bio vocab R-Z", body = [[
# Bio vocab R-Z
- **Recessive**: shows only with two copies.
- **Replication**: copying DNA.
- **Respiration**: glucose and oxygen make ATP, CO2 and water.
- **Ribosome**: builds proteins.
- **RNA**: single-stranded, has U. Types: mRNA, tRNA, rRNA.
- **Selective permeability**: membrane lets some things through.
- **Speciation**: new species forms.
- **Species**: group that breed and have fertile young.
- **Stomata**: leaf pores for gas exchange.
- **Substrate**: what an enzyme works on.
- **Transcription**: DNA to mRNA.
- **Translation**: mRNA to protein.
- **Trait**: a feature, like eye color.
- **Variable**: thing that changes in an experiment. Independent is changed, dependent is measured.
- **Vacuole**: storage sac.
- **Vesicle**: small transport bubble.
- **Virus**: genes in a protein coat. Not cells, not truly alive.
- **Zygote**: fertilized egg, the first cell.
]] }
