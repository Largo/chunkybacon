# What the page keeps in localStorage. storage.js times every chunky_* key
# and carries it into a progress file or a connected folder. A cell's code
# is saved when the kernel (main.rb) runs it, through App#save_code.
require 'json'

module ChunkyShell
  module Store
    CODE_PREFIX = "chunky_cell_"
    # the key a cell's code had before fingerprints: chunky_cell_<lang>_<id>_<idx>
    LEGACY_CODE_KEY = /^chunky_cell_([a-z]+)_(.+)_([0-9]+)$/
    # Where the code cells of the lessons from before fingerprints sit now:
    # id => { old index => index now }, the same in de, en and ja. The
    # show_objects demos went in before the exercises of arrays, hashes and
    # klassen (2026-10), then new demo cells before the exercises of most
    # lessons (2026-10-16). A change that moves code cells again updates
    # this table: node tools/legacy_cell_moves.js prints it (and
    # test/shell/course_store_view_test.rb checks it); a lesson not in it
    # kept its indices.
    # a cell's key with its fingerprint: chunky_cell_<lang>_<id>_<idx>@<fingerprint>
    CODE_KEY = /^chunky_cell_([a-z]+)_(.+)_([0-9]+)@([0-9a-z]+)$/
    LEGACY_MOVES = {
      "hallo" => { 5 => 7 },
      "rechnen" => { 5 => 13 },
      "variablen" => { 5 => 9 },
      "strings" => { 5 => 13 },
      "wenn" => { 3 => 13 },
      "schleifen" => { 5 => 13 },
      "arrays" => { 7 => 16 },
      "hashes" => { 3 => 16 },
      "methoden" => { 6 => 11 },
      "klassen" => { 3 => 15 },
      "module" => { 6 => 8, 8 => 14 },
      "html" => { 7 => 13 },
      "bigdecimal" => { 9 => 11 },
      "tl-parsing" => { 3 => 9, 5 => 11 },
      "tl-methods" => { 3 => 7, 5 => 9 },
      "tl-classes" => { 5 => 9 },
      "tl-mixins" => { 3 => 5 },
      "tl-cli" => { 4 => 5 },
      "tl-pattern" => { 5 => 13 },
      "tl-meta" => { 5 => 7 },
      "tl-quality" => { 3 => 5 }
    }.freeze

    def self.get(key, default = "")
      value = JSG.w.localStorage.getItem(key)
      value.nil? || value == "" || value == "null" ? default : value
    end

    def self.set(key, value) = JSG.w.localStorage.setItem(key, value)
    def self.remove(key) = JSG.w.localStorage.removeItem(key)

    # A cell's saved code: chunky_cell_<lang>_<id>_<idx>@<fingerprint of the
    # cell's starter code>. When a lesson's cells change - cells inserted
    # before this one, its starter rewritten - the cell now at idx has
    # another fingerprint and opens with its starter; what was saved for
    # the old cell stays in storage, unused, instead of landing in the
    # wrong cell.
    def self.code_key(lang, id, idx, starter) = "#{CODE_PREFIX}#{lang}_#{id}_#{idx}@#{fingerprint(starter)}"

    # An editable tab of a Pico lesson's cell (design §2.3): the key of the
    # cell's code for the tab's own starter, and "~<name>". It has an "@",
    # so migrate_code_keys leaves it alone.
    def self.tab_key(lang, id, idx, name, starter) = "#{code_key(lang, id, idx, starter)}~#{name}"

    # A polynomial hash of the bytes, mod 2^31 - 1, in base 36 (at most six
    # characters). PicoRuby has each_byte (probed); the numbers stay well
    # inside its 64-bit Integer.
    def self.fingerprint(code)
      hash = 0
      code.to_s.each_byte { |byte| hash = (hash * 31 + byte) % 2_147_483_647 }
      hash.to_s(36)
    end

    # Saved code under a key without a fingerprint - this browser's from
    # before, or one that an old progress file or a folder brings in - moves
    # to the fingerprinted key of the cell it was saved for (LEGACY_MOVES).
    # Where that key exists already, the newer of the two stays (storage.js's
    # change times). The old key is removed, so storage.js sends its removal
    # along and an old copy cannot bring it back. A key this course has no
    # cell for stays as it is.
    def self.migrate_code_keys(course)
      keys = JSG.w.Object.keys(JSG.w.localStorage).to_a.select { |key| key.start_with?(CODE_PREFIX) }
      return if keys.empty?

      times = change_times
      won = {}
      keys.each do |key|
        next if key.include?("@")

        move_code(key, legacy_target(course, key), times, won)
      end
      migrate_moved_cells(course, keys, times, won)
    end

    # the code under +key+ goes to +target+ (nil: it stays), where the newer
    # of the two wins. Two keys can have one target (an old key and a moved
    # one, or two moved ones): +won+ keeps the change time of what a target
    # holds after a move - +times+ is from before and knows nothing of it -
    # so the next key is compared with that, in both passes.
    def self.move_code(key, target, times, won)
      return if target.nil?

      code = JSG.w.localStorage.getItem(key)
      from = changed_at(times, key)
      at = won[target] || changed_at(times, target)
      # a target that is not there but has a change time was removed then
      # (a reset): older code does not bring it back
      if from > at || (at == 0 && JSG.w.localStorage.getItem(target).nil?)
        set(target, code)
        keep_time(target, from)
        won[target] = from
      end
      remove(key)
    end

    # storage.js times every write with now. Code that only moved keeps
    # the time it was typed at, so a newer copy that comes in later (a
    # progress file, the folder) still wins over it. No known time: now.
    def self.keep_time(key, time)
      return unless time > 0

      times = change_times
      return if times.nil?

      times[key] = time
      JSG.w.localStorage.setItem("chunkysync_times", JSG.w.JSON.stringify(times))
    end

    # A lesson that gets a cell put in or taken out moves the cells below
    # to other indices. Their starters, and so their fingerprints, stay: a
    # saved key whose lesson no longer has that cell at that index, but has
    # exactly one code cell with that fingerprint elsewhere, moves there
    # (the newer one wins, as above). Only a cell whose starter text changed
    # opens with its starter again. Two cells with the same starter cannot
    # be told apart: such a key stays where it is. A tab's key ("~name")
    # is left alone.
    def self.migrate_moved_cells(course, keys, times, won)
      prints = {}
      keys.each do |key|
        next if !key.include?("@") || key.include?("~")

        move_code(key, moved_target(course, key, prints), times, won)
      end
    end

    # the key of the one cell elsewhere in the lesson that has the key's
    # fingerprint, or nil (the cell is where the key says, or nowhere, or
    # in two places). +prints+: each lesson's fingerprints, worked out once.
    def self.moved_target(course, key, prints)
      m = key.match(CODE_KEY)
      return nil if m.nil? || !course.lang?(m[1])

      lang = m[1]
      id = m[2]
      lesson = course.index(id)
      return nil if lesson.nil?

      idx = m[3].to_i
      cells = course.cells(lesson, lang)
      here = cells[idx]
      return nil if !here.nil? && %w[c x].include?(here.t) && fingerprint(here.code) == m[4]

      name = "#{lang}/#{id}"
      if prints[name].nil?
        list = []
        cells.each_with_index { |cell, i| list << [i, fingerprint(cell.code)] if %w[c x].include?(cell.t) }
        prints[name] = list
      end
      found = prints[name].select { |pair| pair[1] == m[4] }
      return nil unless found.length == 1

      "#{CODE_PREFIX}#{lang}_#{id}_#{found[0][0]}@#{m[4]}"
    end

    # the fingerprinted key a key without one belongs to, or nil
    def self.legacy_target(course, key)
      m = key.match(LEGACY_CODE_KEY)
      return nil if m.nil? || !course.lang?(m[1])

      id = m[2]
      lesson = course.index(id)
      return nil if lesson.nil?

      idx = m[3].to_i
      moves = LEGACY_MOVES[id]
      idx = moves[idx] || idx if moves
      cell = course.cells(lesson, m[1])[idx]
      return nil if cell.nil? || !%w[c x].include?(cell.t)

      code_key(m[1], id, idx, cell.code)
    end

    # storage.js's change times (key => ms since 1970), nil if unreadable
    def self.change_times
      times = JSG.w.JSON.parse(get("chunkysync_times", "{}"))
      times.is_a?(JS::Object) ? times : nil
    rescue StandardError
      nil
    end

    def self.changed_at(times, key)
      time = times.nil? ? nil : times[key]
      time.nil? ? 0 : time
    end

    # finished lesson ids; JavaScript parses (PicoRuby's JSON.parse is slow)
    def self.done_ids
      list = JSG.w.JSON.parse(get("chunky_done", "[]"))
      list.is_a?(JS::Object) ? list.to_a : []
    rescue StandardError
      []
    end

    def self.mark_done(id)
      ids = done_ids
      return if ids.include?(id)

      ids << id
      set("chunky_done", JSON.generate(ids))
    end
  end
end
