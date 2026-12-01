# frozen_string_literal: true

module Dirload
  # Unloads a directory dirload() loaded so it can be loaded again. The constants its files define go and its Ruby files
  # can be required again. Constants that were defined before it loaded stay, like a gem's class the directory reopens.
  module Unloader
    class << self
      # Notes the constants the directory defines once its files are mapped, before its autoloads define any.
      def track(path:, loaded_paths:)
        names = loaded_paths.keys.flat_map { |file_path| defined_names(Lowkey[file_path]) }.uniq
        directories[path] = { names: names.reject { |name| defined_constant?(name) }, ruby_paths: loaded_paths.keys.grep(/\.rb\z/) }
      end

      # The names of the outermost constants removed, as their classes' nested constants go with them.
      def unload(path:)
        directory = directories.delete(path)
        return [] unless directory

        directory[:ruby_paths].each { |file_path| $LOADED_FEATURES.delete(file_path) }
        outermost(directory[:names]).select { |name| remove_constant(name) }
      end

      private

      def directories
        @directories ||= {}
      end

      # Its classes and modules and the constants it assigns, like "Tag = Data.define" or "COUNT = 5" in a class.
      def defined_names(file_proxy)
        return [] unless file_proxy

        [*file_proxy.definitions.keys, *file_proxy.constants]
      end

      def outermost(names)
        names.reject { |name| names.any? { |other| name.start_with?("#{other}::") } }
      end

      def defined_constant?(name)
        Object.const_defined?(name)
      rescue NameError
        false
      end

      def remove_constant(name)
        parent_name, _, constant = name.rpartition('::')
        parent = parent_name.empty? ? Object : Object.const_get(parent_name)
        return false unless parent.const_defined?(constant, false)

        parent.send(:remove_const, constant)
        true
      rescue NameError
        false
      end
    end
  end
end
