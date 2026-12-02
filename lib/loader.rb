# frozen_string_literal: true

module Dirload
  # Autoloads the constants a file uses from the files that define them, so a file can use a class or a constant like
  # "Tag = Data.define" from another file whichever loads first.
  class Loader
    class << self
      def add_autoloads(file_proxy:)
        file_proxy.dependencies.filter_map do |dependency|
          name, dependency_proxy = definition(dependency:)
          # Ruby autoloads with require which only loads Ruby files so RBX files are evaluated first instead.
          next unless dependency_proxy&.file_path&.end_with?('.rb') && !dependency_proxy.equal?(file_proxy)

          parent_name, _, constant = name.rpartition('::')
          parent = namespace_module(parent_name)
          # A constant that's defined or already autoloads, like a gem's class, is left as it is.
          next if parent.nil? || parent.const_defined?(constant, false)

          parent.autoload(constant.to_sym, dependency_proxy.file_path)
          { origin: file_proxy.file_path, name:, file_path: dependency_proxy.file_path }
        end
      end

      # The RBX files a file uses directly or through the Ruby files it uses. Autoload can't load them so they're evaluated first.
      def rbx_paths(file_proxy:, seen: Set.new)
        return [] unless file_proxy && seen.add?(file_proxy)

        file_proxy.dependencies.flat_map do |dependency|
          _, dependency_proxy = definition(dependency:)
          next [] if dependency_proxy.nil? || dependency_proxy.equal?(file_proxy)
          next [dependency_proxy.file_path] if dependency_proxy.file_path.end_with?('.rbx')

          rbx_paths(file_proxy: dependency_proxy, seen:)
        end.uniq
      end

      private

      # Where a constant used in a namespace is defined, as Ruby looks it up. "Shelf::Tag" is Shelf::Tag if a file
      # defines it and otherwise Tag. A constant no file defines comes from a gem or Ruby itself.
      def definition(dependency:)
        *namespace, constant = dependency.split('::')

        loop do
          name = [*namespace, constant].join('::')
          proxies = Lowkey[name]
          return [name, proxies.first] if proxies.is_a?(Array) && proxies.any?
          return if namespace.empty?

          namespace.pop
        end
      end

      # The module a constant is in, without loading anything to find it. A module the files only define as a module,
      # like "module Shelves", is made now so its constants can autoload, as "module Shelves" reopens it. A class can't
      # be made early, so a constant in a class that isn't loaded yet is left to load in its turn.
      def namespace_module(name)
        path = []
        name.split('::').reduce(Object) do |namespace, constant|
          path << constant
          next namespace.const_get(constant, false) if namespace.const_defined?(constant, false) && !namespace.autoload?(constant)
          return nil unless only_module?(path.join('::')) && !namespace.const_defined?(constant, false)

          namespace.const_set(constant, Module.new)
        end
      end

      def only_module?(name)
        definitions = Array(Lowkey[name]).map { |file_proxy| file_proxy.definitions[name] }
        definitions.any? && definitions.none? { |definition| definition.nil? || definition.is_a?(Lowkey::ClassProxy) }
      end
    end
  end
end
