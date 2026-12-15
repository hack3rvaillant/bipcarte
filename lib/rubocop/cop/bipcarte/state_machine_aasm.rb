# frozen_string_literal: true

require "rubocop"

module RuboCop
  module Cop
    module Bipcarte
      # Impose la gem AASM pour toute state machine de statut d'un modèle.
      #
      # Un modèle de `app/models` qui gère un cycle de vie de statut doit contenir
      # `include AASM` (et son bloc `aasm`) plutôt qu'une machine maison
      # (enum Rails sur `status`/`state`, validation d'inclusion, table de
      # transitions, méthode `transition_to!` ou mises à jour de `status` vers
      # plusieurs valeurs).
      #
      # Attributs reconnus : `status`, `state` et tout attribut suffixé
      # `*_status` / `*_state` (ex. `payment_status`, `delivery_state`).
      #
      # Le cop ne signale pas un modèle sans statut de cycle de vie, un enum
      # portant sur un autre attribut (ex. `MenuItem` station) ni un modèle qui
      # inclut AASM. Voir QUALITE.md (COM-86).
      class StateMachineAasm < Base
        MSG = "State machine de statut sans AASM : ajoute `include AASM` et un bloc `aasm` " \
              "(pas d'enum Rails sur status/state, de validation d'inclusion ni de transitions maison)."

        STATUS_ATTRIBUTE_PATTERN = /\A(?:[a-z0-9_]+_)?(?:status|state)\z/
        UPDATE_METHODS = %i[update update! update_column update_columns update_attribute].freeze

        def on_class(node)
          return if aasm_included?(node)
          return unless state_machine_markers?(node)

          add_offense(node.loc.name)
        end

        private

        def aasm_included?(class_node)
          return false unless class_node.body

          each_node(class_node.body).any? do |node|
            node.send_type? && node.method_name == :include &&
              node.arguments.any? { |argument| aasm_const?(argument) }
          end
        end

        def aasm_const?(node)
          node.const_type? && node.const_name.split("::").last == "AASM"
        end

        def state_machine_markers?(class_node)
          body = class_node.body
          return false unless body

          nodes = each_node(body)
          enum_on_status?(nodes) ||
            inclusion_on_status?(nodes) ||
            transitions_constant?(nodes) ||
            transition_to_method?(nodes) ||
            multiple_status_updates?(nodes)
        end

        def each_node(root)
          [ root, *root.each_descendant ]
        end

        def enum_on_status?(nodes)
          nodes.any? do |node|
            node.send_type? && node.method_name == :enum && enum_targets_status?(node)
          end
        end

        def enum_targets_status?(node)
          first = node.arguments.first
          return false unless first

          if first.hash_type?
            first.pairs.any? { |pair| status_key?(pair.key) }
          else
            status_attribute?(first)
          end
        end

        def inclusion_on_status?(nodes)
          nodes.any? do |node|
            next false unless node.send_type?

            case node.method_name
            when :validates then validates_inclusion_of_status?(node)
            when :validates_inclusion_of then node.arguments.first && status_attribute?(node.arguments.first)
            else false
            end
          end
        end

        def validates_inclusion_of_status?(node)
          has_status = node.arguments.any? { |argument| status_attribute?(argument) }
          has_inclusion = node.arguments.any? do |argument|
            argument.hash_type? && argument.pairs.any? { |pair| pair.key.sym_type? && pair.key.value == :inclusion }
          end
          has_status && has_inclusion
        end

        def transitions_constant?(nodes)
          nodes.any? do |node|
            node.casgn_type? && node.children[1].to_s.end_with?("_TRANSITIONS")
          end
        end

        def transition_to_method?(nodes)
          nodes.any? do |node|
            (node.def_type? || node.defs_type?) && node.method_name == :transition_to!
          end
        end

        def multiple_status_updates?(nodes)
          values_by_attribute = Hash.new { |hash, key| hash[key] = [] }
          nodes.each do |node|
            attribute, value = status_update_value(node)
            values_by_attribute[attribute] << value if attribute && value
          end

          values_by_attribute.values.any? { |values| values.uniq.size >= 2 }
        end

        def status_update_value(node)
          return nil unless node.send_type?

          if UPDATE_METHODS.include?(node.method_name)
            update_hash = node.arguments.find(&:hash_type?)
            return nil unless update_hash

            pair = update_hash.pairs.find { |candidate| status_key?(candidate.key) }
            return nil unless pair

            [ pair.key.value.to_s, literal_value(pair.value) ]
          else
            attribute = self_assignment_attribute(node)
            return nil unless attribute

            [ attribute, literal_value(node.arguments.first) ]
          end
        end

        def self_assignment_attribute(node)
          return nil unless node.receiver&.self_type?

          method_name = node.method_name.to_s
          return nil unless method_name.end_with?("=")

          attribute = method_name.delete_suffix("=")
          attribute if status_attribute_name?(attribute)
        end

        def literal_value(node)
          return nil unless node

          case node.type
          when :str, :sym then node.value.to_s
          when :dstr then node.source
          end
        end

        def status_key?(key)
          key.sym_type? && status_attribute_name?(key.value.to_s)
        end

        def status_attribute?(node)
          node.sym_type? && status_attribute_name?(node.value.to_s)
        end

        def status_attribute_name?(name)
          STATUS_ATTRIBUTE_PATTERN.match?(name)
        end
      end
    end
  end
end
