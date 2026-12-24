# frozen_string_literal: true

# Chunky Mini: a tiny stand-in language model for the RubyLLM lessons
# (llm-chat to llm-rag). `require "chunky_llm"` after `require "ruby_llm"`
# registers it with RubyLLM as the provider :chunky, with two models:
#
#   chunky-mini   chats, calls tools, fills a schema
#   chunky-embed  turns text into vectors (64 numbers)
#
# and makes them the defaults, so `RubyLLM.chat` and `RubyLLM.embed` work
# with no API key and no network. Everything else - Chat, Message, Tool,
# Agent, Schematist, streaming, tokens, cost, the tool loop - is the real
# RubyLLM gem: only the request never leaves the page.
#
# It is no neural network, just rules: it reads English and German (the
# lessons' code is English for en, ja, fr and it, German for de), knows a
# handful of things, remembers what the chat said, follows a few kinds of
# instructions, picks a tool whose description shares words with the
# question, and fills a schema from the words it finds. Its prices are
# pretend prices, close to a small real model's.
#
# Plain Ruby, no JS: the check harness loads it under CRuby as well.

require "json"
require "ruby_llm"

module ChunkyLLM
  MODEL = "chunky-mini"
  EMBED_MODEL = "chunky-embed"
  DIMENSIONS = 64

  MODELS = [
    {
      "id" => MODEL, "name" => "Chunky Mini", "provider" => "chunky", "family" => "chunky",
      "created_at" => "2026-12-04 00:00:00 UTC", "context_window" => 8192, "max_output_tokens" => 1024,
      "knowledge_cutoff" => nil,
      "modalities" => { "input" => ["text"], "output" => ["text"] },
      "capabilities" => %w[function_calling structured_output parallel_tool_calls tool_choice],
      "pricing" => { "text_tokens" => { "standard" => { "input_per_million" => 1.0, "output_per_million" => 5.0 } } },
      "metadata" => { "source" => "chunkybacon" }
    },
    {
      "id" => EMBED_MODEL, "name" => "Chunky Embed", "provider" => "chunky", "family" => "chunky",
      "created_at" => "2026-12-04 00:00:00 UTC", "context_window" => 8192, "max_output_tokens" => DIMENSIONS,
      "knowledge_cutoff" => nil,
      "modalities" => { "input" => ["text"], "output" => ["embeddings"] },
      "capabilities" => [],
      "pricing" => { "text_tokens" => { "standard" => { "input_per_million" => 0.02, "output_per_million" => 0 } } },
      "metadata" => { "source" => "chunkybacon" }
    }
  ].freeze

  # ---------- reading text ----------

  STOP_WORDS = %w[
    a an the and or but of to in on at for with by from is are was were be been am do does did
    i you he she it we they me my your our their this that these those what which who whom how
    can could would should will shall may might must please tell about there here not no yes when
    der die das den dem des ein eine einen einem einer und oder aber von zu im in am an auf fuer
    für mit bei aus ist sind war waren bin bist sein ich du er sie es wir ihr mich mir dich dir
    mein dein unser was welche welcher wer wie kann kannst koennen können bitte nicht kein ja
    nein noch schon auch nur so sehr mal dass wann wo
  ].freeze

  def self.words(text)
    text.to_s.downcase.scan(/[[:alpha:]][[:alnum:]'’]*/).map { |w| w.delete("'’") }
  end

  # a crude stemmer, good enough for English and German plurals and verbs
  def self.stem(word)
    w = word.downcase.tr("äöüß", "aous")
    w = w.sub(/(ungen|ingen|ing|ness|ment|ies|es|en|er|ed|e|s|n)\z/, "") if w.length > 4
    w
  end

  def self.stems(text)
    words(text).reject { |w| STOP_WORDS.include?(w) || w.length < 3 }.map { |w| stem(w) }
  end

  def self.german?(text)
    return true if text.to_s.downcase.match?(/[äöüß]/)

    (words(text) & %w[ich du ist und der das nicht wie wer bitte hallo heisse mein dein sind
                      kannst welche warum wetter gib schreib antworte]).any?
  end

  def self.numbers(text)
    text.to_s.scan(/-?\d+(?:[.,]\d+)?/).map { |n| n.include?(".") || n.include?(",") ? n.tr(",", ".").to_f : n.to_i }
  end

  CAP_SKIP = %w[I Ich Du Sie Er Es Wir Ihr Hello Hallo Hi Hey Please Bitte Thanks Danke What Was Wer Wie Who How
                Where Wo Welche Which When Wann Why Warum The Der Die Das A An Ein Eine Is Ist Are Sind Can Kann
                Kannst Could Would Will Should Do Does Did Tell Sag Give Gib Show Zeig Find Finde My Mein Meine Your
                Dein Deine And Und Or Oder But Aber In Im Am On Auf At Ruby It This That There Today Tomorrow Heute
                Morgen Yes No Ja Nein Order Orders Bestellung Answer Antworte Write Schreib Make Mach Please].freeze

  PLACE_WORDS = /\b(?:in|from|to|near|at|aus|nach|bei|von)\s+([[:upper:]][[:alpha:]-]+)/

  # Words that look like names: capitalised, and not one of the words that
  # start a question. German capitalises every noun, so in a German text
  # only a word after "in", "aus", "heisst" and the like counts, or one
  # starting a sentence before a verb ("Anna wohnt in Bern").
  def self.names(text)
    s = text.to_s
    found =
      if german?(s)
        s.scan(/(?:\A|[.!?]\s+)([[:upper:]][[:alpha:]-]+)(?=\s+(?:ist|wohnt|heisst|heißt|hat|kommt|lebt|arbeitet|mag|sagt|fragt)\b)/).flatten +
          s.scan(/\b(?:in|aus|nach|bei|von|heisst|heiße|heisse|heißt|namens)\s+([[:upper:]][[:alpha:]-]+(?:\s*(?:,|und|oder)\s*[[:upper:]][[:alpha:]-]+)*)/)
           .flatten.flat_map { |list| list.split(/\s*(?:,|\bund\b|\boder\b)\s*/) }
      else
        s.scan(/(?:\A|[^[:alpha:]])([[:upper:]][[:alpha:]-]+)/).flatten
      end
    found.reject { |w| CAP_SKIP.include?(w) || STOP_WORDS.include?(w.downcase) && w.length < 4 }.uniq
  end

  def self.places(text)
    text.to_s.scan(PLACE_WORDS).flatten.reject { |w| CAP_SKIP.include?(w) }.uniq
  end

  def self.quoted(text)
    text.to_s.scan(/"([^"]+)"|„([^“"]+)[“"]|«\s*([^»]+?)\s*»|“([^”]+)”|'([^']+)'/).map(&:compact).flatten
  end

  # ---------- meaning: embeddings ----------

  # words that mean the same thing for the search lesson: English and German
  CONCEPTS = {
    "return" => %w[return returns returned back zurück zurueck zurücksenden zurückschicken zurückgeben zurueckgeben
                   rückgabe rueckgabe rücksendung rücksendungen retoure umtausch umtauschen exchange refund],
    "ship" => %w[ship shipping shipped deliver delivery delivered parcel parcels package post courier versand versenden
                 verschickt verschicken liefern lieferung paket pakete kurier arrive arrives arrived ankommen angekommen
                 ordered bestellt],
    "pay" => %w[pay paid payment price cost costs money card invoice bill bezahlen zahlen bezahlung preis kosten kostet geld karte rechnung twint],
    "time" => %w[day days week weeks hour hours time tag tage woche wochen stunde stunden zeit],
    "open" => %w[open opens opening hours closed öffnen geöffnet offen öffnungszeiten geschlossen],
    "size" => %w[size sizes fit fits small large big größe groesse grösse passt klein gross groß],
    "fox" => %w[fox foxes chunky fuchs füchse fuechse],
    "food" => %w[bacon food eat eats hungry snack speck essen frisst hunger futter],
    "sleep" => %w[sleep sleeps night bed tired schlafen schläft nacht bett müde],
    "ruby" => %w[ruby gem gems code program programming programmieren],
    "weather" => %w[weather rain raining sunny sun snow cold warm wetter regen regnet regnen sonne sonnig schnee kalt],
    "wash" => %w[wash washing clean machine waschen waschmaschine sauber reinigen],
    "gift" => %w[gift present voucher vouchers geschenk gutschein gutscheine geschenkgutschein geschenkgutscheine]
  }.freeze
  CONCEPT_OF = CONCEPTS.each_with_object({}) do |(concept, list), map|
    list.each { |w| map[stem(w)] = concept }
  end.freeze

  def self.features(text)
    stems(text).map { |s| CONCEPT_OF.fetch(s, s) }
  end

  # Each word (or concept) points in a direction of its own: 64 numbers
  # drawn from a generator seeded with the word, the same on every run. A
  # text is the sum of its words' directions, scaled to length 1 - so texts
  # sharing words or concepts point the same way, and unrelated ones nearly
  # at right angles, as with a real embedding model.
  def self.direction(feature)
    seed = feature.each_byte.reduce(2166136261) { |h, b| ((h ^ b) * 16777619) & 0xffffffff }
    Array.new(DIMENSIONS) do
      seed = (seed * 1103515245 + 12345) & 0x7fffffff
      seed / 1073741823.5 - 1.0
    end
  end

  def self.embed_one(text)
    v = Array.new(DIMENSIONS, 0.0)
    features(text).each { |f| direction(f).each_with_index { |x, i| v[i] += x } }
    norm = Math.sqrt(v.sum { |x| x * x })
    return v if norm.zero?

    v.map { |x| (x / norm).round(4) }
  end

  def self.similarity(a, b)
    fa = features(a).tally
    fb = features(b).tally
    fa.sum { |f, n| [n, fb.fetch(f, 0)].min }
  end

  # ---------- replying ----------

  REPLIES = {
    en: {
      hello: "Hello! I'm Chunky Mini, a very small language model. Ask me something about Ruby or about foxes.",
      me: "I'm Chunky Mini, a tiny language model that lives in this page. I'm not a real neural network, just a few hundred lines of Ruby rules - but RubyLLM talks to me exactly as it talks to Claude, GPT or Gemini.",
      matz: "Ruby was created by Yukihiro \"Matz\" Matsumoto in Japan and first released in 1995.",
      ruby: "Ruby is a programming language made for programmer happiness: everything is an object, and code reads almost like English.",
      fox: "Foxes are clever, curious and quick. Chunky the fox loves bacon - chunky bacon!",
      name: "Nice to meet you, %s!",
      your_name: "Your name is %s - you told me earlier in this chat.",
      no_name: "I don't know your name yet. This chat has no earlier message where you told me.",
      math: "%s is %s.",
      unknown: "I'm only a tiny model with a small notebook, and I don't know about that. A large model would answer here - and your Ruby code would stay exactly the same.",
      notes: "According to the notes I was given: %s",
      tool: "Here is what %s says: %s",
      tool_error: "The tool %s reported a problem: %s"
    },
    de: {
      hello: "Hallo! Ich bin Chunky Mini, ein sehr kleines Sprachmodell. Frag mich etwas über Ruby oder über Füchse.",
      me: "Ich bin Chunky Mini, ein winziges Sprachmodell, das in dieser Seite wohnt. Ich bin kein echtes neuronales Netz, nur ein paar hundert Zeilen Ruby-Regeln - aber RubyLLM spricht mit mir genau so wie mit Claude, GPT oder Gemini.",
      matz: "Ruby wurde von Yukihiro «Matz» Matsumoto in Japan erfunden und 1995 zum ersten Mal veröffentlicht.",
      ruby: "Ruby ist eine Programmiersprache, die Programmierenden Freude machen soll: Alles ist ein Objekt, und Code liest sich fast wie Englisch.",
      fox: "Füchse sind schlau, neugierig und schnell. Chunky der Fuchs liebt Speck - Chunky Bacon!",
      name: "Freut mich, %s!",
      your_name: "Du heisst %s - das hast du mir vorhin in diesem Chat gesagt.",
      no_name: "Ich weiss deinen Namen noch nicht. In diesem Chat steht keine frühere Nachricht, in der du ihn mir gesagt hast.",
      math: "%s ergibt %s.",
      unknown: "Ich bin nur ein winziges Modell mit einem kleinen Notizbuch, und davon weiss ich nichts. Ein grosses Modell würde hier antworten - und dein Ruby-Code bliebe genau gleich.",
      notes: "Laut den Notizen, die ich bekommen habe: %s",
      tool: "Das sagt das Werkzeug %s: %s",
      tool_error: "Das Werkzeug %s meldet ein Problem: %s"
    }
  }.freeze

  # "I'm Kaz" only with a capital and nothing but the name: "I'm hungry",
  # "I'm Swiss" and "I'm Kaz's friend" give none
  NAME_GIVEN = /(?:\b(?:my name(?:['’]s| is)|i am called|i['’]m called|call me|ich heisse|ich heiße|mein name ist|nenn mich)\s+|(?-i:\bI(?:['’]m| am)\s+(?=[[:upper:]][[:alpha:]-]*(?:\s*[.,!?]|\s*\z|\s+and\b))(?!(?:German|English|Swiss|French|Italian|Japanese|American|British|Austrian)\b)))([[:alpha:]][[:alpha:]-]*)/i
  NAME_ASKED = /\b(?:what(?:'s| is) my name|who am i|wie heisse ich|wie heiße ich|wer bin ich|wie ist mein name|weisst du,? wie ich heisse)\b/i

  def self.reply_language(text, instructions)
    ins = instructions.to_s.downcase
    return :de if ins.match?(/\b(german|deutsch)\b/)
    return :en if ins.match?(/\b(english|englisch)\b/)

    german?(text) ? :de : :en
  end

  def self.math(text)
    m = text.match(%r{(-?\d+(?:\.\d+)?)\s*([-+*/x×÷]|mal|plus|minus|geteilt durch|times|divided by)\s*(-?\d+(?:\.\d+)?)}i)
    return unless m

    a = m[1].include?(".") ? m[1].to_f : m[1].to_i
    b = m[3].include?(".") ? m[3].to_f : m[3].to_i
    value = case m[2].downcase
            when "+", "plus" then a + b
            when "-", "minus" then a - b
            when "*", "x", "×", "mal", "times" then a * b
            else
              return if b.zero?

              (a % b).zero? ? a / b : a.fdiv(b).round(4)
            end
    [m[0].strip, value]
  end

  def self.answer(user_texts, instructions)
    text = user_texts.last.to_s
    lang = reply_language(text, instructions)
    r = REPLIES.fetch(lang)
    low = text.downcase

    if (m = text.match(NAME_GIVEN))
      format(r[:name], m[1])
    elsif low.match?(NAME_ASKED)
      earlier = user_texts[0...-1].reverse.lazy.map { |t| t.to_s.match(NAME_GIVEN) }.find(&:itself)
      earlier ? format(r[:your_name], earlier[1]) : r[:no_name]
    elsif (calc = math(text))
      format(r[:math], *calc)
    elsif low.match?(/\b(who|wer)\b.*\b(made|created|invented|wrote|erfunden|erschaffen|gemacht|geschrieben|entwickelt)\b/) && low.include?("ruby") || low.include?("matz")
      r[:matz]
    elsif low.match?(/\b(who|what) are you\b|\bwer bist du\b|\bwas bist du\b|\byour name\b|\bdein name\b|\bheisst du\b|\bheißt du\b/)
      r[:me]
    elsif (notes = best_note(text, instructions))
      format(r[:notes], notes)
    elsif low.match?(/\bruby\b/)
      r[:ruby]
    elsif low.match?(/(?<![[:alpha:]])(fox|foxes|fuchs|füchse|füchsen|chunky)(?![[:alpha:]])/)
      r[:fox]
    elsif low.match?(/\A\W*(hello|hi|hey|hallo|grüezi|gruezi|servus|moin|good (morning|day))\b/)
      r[:hello]
    else
      r[:unknown]
    end
  end

  # Text the instructions brought along (RAG: "Answer from these notes: ...")
  # - the sentence that shares the most meaning with the question.
  def self.best_note(text, instructions)
    ins = instructions.to_s
    return unless ins.match?(/\n|notes|context|facts|notiz|kontext|fakten|faq|document|dokument/i)

    sentences = ins.split(/(?<=[.!?])\s+|\n+/).map(&:strip).reject(&:empty?)
    sentences.reject! { |s| s.match?(/\A(answer|antworte|use|nutze|benutze|you are|du bist|be |sei )/i) && s.end_with?(":") }
    scored = sentences.map { |s| [similarity(text, s), s] }.select { |score, _| score.positive? }
    scored.max_by(&:first)&.last&.sub(/\A[-*•]\s*/, "")
  end

  # What the system prompt asks for, applied to a finished reply.
  def self.styled(reply, instructions)
    ins = instructions.to_s.downcase
    return reply if ins.empty?

    if ins.match?(/\b(short|brief|one sentence|kurz|knapp|einem satz)/)
      reply = reply[/\A.*?[.!?](?=\s|\z)/m] || reply
    end
    reply = "Arr! #{reply} ⚓" if ins.match?(/pira/)
    reply = reply.upcase if ins.match?(/\b(shout|capital|uppercase|caps|schrei|grossbuchstaben|großbuchstaben)/)
    reply = "#{reply} 🦊" if ins.match?(/\b(emoji|fox|fuchs)\b/)
    reply
  end

  # ---------- tools ----------

  # A tool as the request lists it: { name:, description:, parameters: }
  # (a JSON Schema of its arguments).
  def self.tool_words(tool)
    params = (tool.dig(:parameters, :properties) || {}).map { |name, prop| "#{name.to_s.tr('_', ' ')} #{prop[:description]}" }
    features([tool[:name].to_s.tr("_", " "), tool[:description].to_s, *params].join(" ")).to_set
  end

  # The tool whose name and description share the most words with the
  # question; nil when none shares any.
  def self.pick_tool(text, tools)
    asked = features(text).to_set
    scored = tools.map { |tool| [(tool_words(tool) & asked).size, tool] }
    best = scored.max_by(&:first)
    best && best.first.positive? ? best.last : nil
  end

  # One set of arguments per call, filled from the question like a schema.
  # A question naming two cities for a tool with one text parameter calls
  # the tool twice, as real models do (parallel tool calls).
  def self.arguments_for(tool, text)
    schema = tool[:parameters] || { type: "object", properties: {} }
    props = schema[:properties] || {}
    plain = props.select { |_, p| Array(p[:type]).first.to_s == "string" && !p[:enum] }
    given = quoted(text)
    if given.empty?
      own = features("#{tool[:name].to_s.tr('_', ' ')} #{tool[:description]}").to_set
      given = names(text).reject { |w| own.include?(CONCEPT_OF.fetch(stem(w), stem(w))) }
    end
    if plain.size == 1 && given.size > 1
      given.first(3).map { |name| fill(schema, text, strings: [name]) }
    else
      [fill(schema, text, strings: given.empty? ? [text.strip] : given)]
    end
  end

  def self.format_result(value)
    case value
    when Hash then value.map { |k, v| "#{k}: #{v}" }.join(", ")
    when Array then value.map { |v| format_result(v) }.join("; ")
    else value.to_s
    end
  end

  # ---------- structured output ----------

  def self.fill(schema, text, strings: nil)
    case schema[:type].to_s
    when "object"
      required = Array(schema[:required]).map(&:to_s)
      props = schema[:properties] || {}
      nums = numbers(text)
      strs = strings ? strings.dup : names(text)
      props.each_with_object({}) do |(name, prop), out|
        value = fill_value(name.to_s, prop, text, nums, strs, given: !strings.nil?)
        out[name.to_s] = value unless value.nil? && !required.include?(name.to_s)
      end
    when "array" then fill_array(schema, text)
    else fill_value("value", schema, text, numbers(text), names(text))
    end
  end

  SUMMARY = /summary|zusammenfassung|description|beschreibung|text|reason|grund|title|titel|subject|betreff/

  def self.fill_value(name, prop, text, nums, strs, given: false)
    type = Array(prop[:type]).first.to_s
    if prop[:enum]
      feats = features(text).to_set
      prop[:enum].find { |v| feats.include?(CONCEPT_OF.fetch(stem(v.to_s), stem(v.to_s))) } ||
        urgency(prop[:enum], text) || prop[:enum].find { |v| %w[other normal anderes andere sonstiges sonstige].include?(v.to_s) } || prop[:enum].first
    elsif %w[integer number].include?(type)
      n = nums.shift
      n && type == "integer" ? n.to_i : n
    elsif type == "boolean"
      features(text).include?(stem(name)) && !text.match?(/\b(not|no|nicht|kein)\b/i)
    elsif type == "array"
      fill_array(prop, text)
    elsif type == "object"
      fill(prop, text)
    elsif given
      strs.shift
    elsif name.match?(SUMMARY) || prop[:description].to_s.match?(/sentence|satz|summar|zusammenfass/i)
      first = text.strip[/\A.*?[.!?](?=\s|\z)/m] || text.strip
      first.length > 100 ? "#{first[0, 97]}..." : first
    elsif name.match?(/city|stadt|ort|place|town|country|land|where|wohnort/)
      place = places(text).find { |w| strs.include?(w) } || places(text).first
      strs.delete(place) if place
      place || strs.shift
    else
      strs.reject! { |w| places(text).include?(w) } if strs.size > 1
      strs.shift || quoted(text).first
    end
  end

  def self.urgency(enum, text)
    urgent = text.match?(/!|\b(urgent|asap|immediately|today|tomorrow|saturday|dringend|sofort|heute|morgen|samstag)\b/i)
    pick = urgent ? %w[urgent high hoch dringend] : %w[normal low niedrig tief]
    pick.lazy.map { |word| enum.find { |v| v.to_s == word } }.find(&:itself)
  end

  def self.fill_array(schema, text)
    items = schema[:items] || { type: "string" }
    if items[:type].to_s == "object"
      text.split(/;|\n|\.\s+|\band\b|\bund\b/).map(&:strip).reject(&:empty?).first(5).map { |part| fill(items, part) }
    elsif %w[integer number].include?(items[:type].to_s)
      numbers(text)
    else
      list = text[/:\s*(.+)\z/m, 1]
      list ? list.split(/,|\band\b|\bund\b/).map { |s| s.strip.sub(/[.!?]\z/, "") }.reject(&:empty?) : names(text)
    end
  end

  def self.symbolize(obj)
    case obj
    when Hash then obj.to_h { |k, v| [k.to_sym, symbolize(v)] }
    when Array then obj.map { |v| symbolize(v) }
    else obj
    end
  end

  # ---------- tokens ----------

  def self.token_count(text)
    (text.to_s.length / 4.0).ceil
  end
end

module ChunkyLLM
  # ---------- the API: what OpenAI's would answer ----------

  # Chunky Mini answers the requests RubyLLM sends, in the JSON of the
  # OpenAI Chat Completions API (POST /v1/chat/completions, /v1/embeddings)
  # - the dialect a great many services and local models speak. So RubyLLM
  # runs its own code all the way: it renders the request, reads the reply,
  # streams the chunks, runs the tools, counts the tokens and prices them.
  module Server
    module_function

    def handle(path, body)
      request = JSON.parse(body.to_s, symbolize_names: true)
      case path
      when %r{/chat/completions\z} then [200, chat(request)]
      when %r{/embeddings\z} then [200, embeddings(request)]
      else [404, { error: { message: "Chunky Mini has no #{path}", type: "not_found" } }]
      end
    end

    def text(content)
      case content
      when Array then content.map { |part| part.is_a?(Hash) ? part[:text].to_s : part.to_s }.join("\n")
      else content.to_s
      end
    end

    # The reply as a message: { content: } or { tool_calls: [...] }.
    def reply(request)
      messages = request[:messages] || []
      user_texts = messages.select { |m| m[:role] == "user" }.map { |m| text(m[:content]) }
      instructions = messages.select { |m| %w[system developer].include?(m[:role]) }.map { |m| text(m[:content]) }.join("\n")
      since_user = messages.reverse.take_while { |m| m[:role] != "user" }.reverse
      results = since_user.select { |m| m[:role] == "tool" }
      tools = (request[:tools] || []).map { |t| t[:function] || t }
      schema = request.dig(:response_format, :json_schema, :schema)

      if results.any?
        { content: from_tools(since_user, results, user_texts.last, instructions) }
      elsif tools.any? && (tool = ChunkyLLM.pick_tool(user_texts.last, tools))
        calls = ChunkyLLM.arguments_for(tool, user_texts.last).map do |args|
          { id: "call_#{format('%08x', rand(2**32))}", type: "function",
            function: { name: tool[:name], arguments: JSON.generate(args) } }
        end
        { content: nil, tool_calls: calls }
      elsif schema
        { content: JSON.generate(ChunkyLLM.fill(schema, user_texts.last.to_s)) }
      else
        { content: ChunkyLLM.styled(ChunkyLLM.answer(user_texts, instructions), instructions) }
      end
    end

    def from_tools(since_user, results, question, instructions)
      names = since_user.flat_map { |m| m[:tool_calls] || [] }.to_h { |c| [c[:id], c.dig(:function, :name)] }
      r = REPLIES.fetch(ChunkyLLM.reply_language(question, instructions))
      lines = results.map do |m|
        name = names.fetch(m[:tool_call_id], "?")
        value = begin
          raw = text(m[:content])
          raw.start_with?("{", "[") ? JSON.parse(raw) : raw
        rescue JSON::ParserError
          raw
        end
        problem = value.is_a?(Hash) && (value["error"] || value["fehler"])
        if problem
          format(r[:tool_error], name, problem)
        else
          format(r[:tool], name, ChunkyLLM.format_result(value))
        end
      end
      ChunkyLLM.styled(lines.join("\n"), instructions)
    end

    def usage(request, message)
      input = (request[:messages] || []).sum { |m| ChunkyLLM.token_count(text(m[:content])) + 4 } +
              (request[:tools] || []).sum { |t| ChunkyLLM.token_count(JSON.generate(t)) }
      output = [ChunkyLLM.token_count(message[:content].to_s + JSON.generate(message[:tool_calls] || [])), 1].max
      { prompt_tokens: input, completion_tokens: output, total_tokens: input + output }
    end

    def chat(request)
      message = reply(request)
      finish = message[:tool_calls] ? "tool_calls" : "stop"
      return stream(request, message, finish) if request[:stream]

      { id: "chatcmpl-#{format('%08x', rand(2**32))}", object: "chat.completion", created: Time.now.to_i,
        model: request[:model], choices: [{ index: 0, message: { role: "assistant", **message }, finish_reason: finish }],
        usage: usage(request, message) }
    end

    # Server-sent events, a word at a time, as a streaming API sends them.
    def stream(request, message, finish)
      id = "chatcmpl-#{format('%08x', rand(2**32))}"
      event = ->(choices, extra = {}) { "data: #{JSON.generate({ id: id, object: 'chat.completion.chunk', model: request[:model], choices: choices, **extra })}\n\n" }
      events = []
      message[:content].to_s.scan(/\S+\s*|\s+/).each_with_index do |word, i|
        delta = i.zero? ? { role: "assistant", content: word } : { content: word }
        events << event.([{ index: 0, delta: delta }])
      end
      (message[:tool_calls] || []).each_with_index do |call, i|
        events << event.([{ index: 0, delta: { tool_calls: [{ index: i, **call }] } }])
      end
      events << event.([{ index: 0, delta: {}, finish_reason: finish }])
      events << event.([], usage: usage(request, message))
      events << "data: [DONE]\n\n"
      events
    end

    def embeddings(request)
      inputs = Array(request[:input])
      { object: "list", model: request[:model],
        data: inputs.each_with_index.map { |t, i| { object: "embedding", index: i, embedding: ChunkyLLM.embed_one(t) } },
        usage: { prompt_tokens: inputs.sum { |t| ChunkyLLM.token_count(t) }, total_tokens: inputs.sum { |t| ChunkyLLM.token_count(t) } } }
    end
  end

  HOST = "chunky.invalid"

  # A Faraday adapter that hands requests for chunky.invalid to the Server
  # above and everything else to Net::HTTP, as Faraday would.
  class Adapter < Faraday::Adapter
    def call(env)
      return Faraday::Adapter::NetHttp.new(@app, @connection_options || {}).call(env) unless env.url.host == HOST

      super
      status, payload = Server.handle(env.url.path, env.body)
      headers = { "content-type" => payload.is_a?(Array) ? "text/event-stream" : "application/json" }
      if env.stream_response? && payload.is_a?(Array)
        save_response(env, status, nil, headers, finished: false)
        env.stream_response { |&on_data| payload.each { |chunk| on_data.call(chunk) } }
        env.response_body = ""
        env.response.finish(env)
      else
        body = payload.is_a?(Array) ? payload.join : JSON.generate(payload)
        save_response(env, status, body, headers)
      end
      @app.call(env)
    end
  end
end

Faraday::Adapter.register_middleware(chunky: ChunkyLLM::Adapter)

module RubyLLM
  module Providers
    # The provider :chunky - an OpenAI-compatible API that lives in the page.
    class Chunky < Provider
      protocol :chat_completions, Protocols::ChatCompletions

      def api_base
        "https://#{ChunkyLLM::HOST}/v1"
      end

      def headers
        { "Authorization" => "Bearer chunky-bacon" }
      end

      class << self
        def local?
          true
        end
      end
    end
  end
end

# Chunky's two models join the registry, so RubyLLM.models finds them and
# prices their tokens like any other model's.
require "tmpdir"
ChunkyLLM::REGISTRY = File.join(Dir.tmpdir, "chunky_llm_models.json")
File.write(ChunkyLLM::REGISTRY, JSON.generate(ChunkyLLM::MODELS))
RubyLLM::Provider.register :chunky, RubyLLM::Providers::Chunky, models: ChunkyLLM::REGISTRY
RubyLLM::Models.instance_variable_set(:@instance, nil) # loaded already? then again, with them
RubyLLM.configure do |config|
  config.default_model = ChunkyLLM::MODEL
  config.default_embedding_model = ChunkyLLM::EMBED_MODEL
  config.faraday_adapter = :chunky
end
