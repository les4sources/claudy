module Word
  # Le conteneur d'un .doc (« Compound File Binary ») : un petit système de
  # fichiers, avec ses secteurs, sa table d'allocation et son répertoire.
  # On n'en lit que les flux de la racine, par leur nom.
  class OleFile
    SIGNATURE = "\xD0\xCF\x11\xE0\xA1\xB1\x1A\xE1".b.freeze
    FREE = 0xFFFFFFFA # à partir d'ici, ce ne sont plus des numéros de secteur

    def initialize(content)
      @content = content
      @sector = 1 << u16(30)
      @mini_sector = 1 << u16(32)
      raise ReadError, "le fichier est abîmé" unless [512, 4096].include?(@sector) && @mini_sector == 64

      @cutoff = u32(56)
      @fat = fat_sectors.flat_map { |number| sector(number).unpack("V*") }
      @entries = directory
      @mini_fat = chain(u32(60)).unpack("V*")
    end

    def stream(name)
      entry = @entries[name] or return
      return chain(entry[:start]).byteslice(0, entry[:size]) if entry[:size] >= @cutoff

      @mini ||= chain(@entries["Root Entry"][:start])
      walk(entry[:start], @mini_fat).map { |number| @mini.byteslice(number * @mini_sector, @mini_sector).to_s }.join.byteslice(0, entry[:size])
    end

    private

    def u16(at) = @content.byteslice(at, 2).to_s.unpack1("v") || 0

    def u32(at) = @content.byteslice(at, 4).to_s.unpack1("V") || 0

    def sector(number) = @content.byteslice((number + 1) * @sector, @sector).to_s

    def fat_sectors
      numbers = @content.byteslice(76, 436).unpack("V*")
      following = u32(68)
      seen = Set.new
      while following < FREE && seen.add?(following)
        *more, following = sector(following).unpack("V*")
        break if following.nil?

        numbers.concat(more)
      end
      numbers.select { |number| number < FREE }
    end

    def walk(start, table)
      numbers = []
      seen = Set.new
      while start && start < FREE && seen.add?(start)
        numbers << start
        start = table[start]
      end
      numbers
    end

    def chain(start) = walk(start, @fat).map { |number| sector(number) }.join

    def directory
      chain(u32(48)).scan(/.{128}/mn).each_with_object({}) do |entry, all|
        length = entry.byteslice(64, 2).unpack1("v")
        next unless length.between?(2, 64)

        name = entry.byteslice(0, length - 2).force_encoding("UTF-16LE").encode("UTF-8", invalid: :replace, undef: :replace)
        all[name] ||= { start: entry.byteslice(116, 4).unpack1("V"), size: entry.byteslice(120, 4).unpack1("V") }
      end
    end
  end
end
