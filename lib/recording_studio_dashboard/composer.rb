# frozen_string_literal: true

module RecordingStudioDashboard
  module AdmitsOneWidget
    def admit(placement_id)
      wanted = placement_id.to_sym
      @rows.each do |row|
        placement = row.placements.find { |item| item.id == wanted }
        next unless placement
        return :forbidden unless visible?(row.visible_if)

        type = @registry.widget(placement.widget)
        return :forbidden unless show_placement?(type, placement)

        return laid_widget(type, placement, nil, loading_mode(type, placement, false))
      end
      :missing
    end
  end

  class Composer
    include AdmitsOneWidget

    def self.call(definition:, context:, overrides: Overrides.none, registry: RecordingStudioDashboard.registry)
      new(definition, context, overrides, registry).call
    end

    def self.admit(definition:, context:, placement_id:, overrides: Overrides.none,
                   registry: RecordingStudioDashboard.registry)
      new(definition, context, overrides, registry).admit(placement_id)
    end

    def self.prepare_widget(type:, placement:, context:)
      instance = allocate
      instance.instance_variable_set(:@context, context)
      instance.send(:prepare, type, placement)
    end

    def initialize(definition, context, overrides, registry)
      @definition = definition
      @context = context
      @registry = registry
      @rows = OverrideApplier.call(definition, overrides, registry)
    end

    def call
      laid = []
      @rows.each do |row|
        next unless visible?(row.visible_if)

        built = lay_row(row, first: laid.empty?)
        next if built.nil?

        laid << built
      end
      Layout.new(id: @definition.id, header: @definition.header, rows: laid)
    end

    private

    def lay_row(row, first:)
      widgets = row.placements.filter_map { |placement| lay_placement(placement, first) }
      return nil if widgets.empty? && row.empty_state.policy == :hide

      apply_spans(row, widgets)
    end

    def lay_placement(placement, first_row)
      type = @registry.widget(placement.widget)
      return nil unless show_placement?(type, placement)

      mode = loading_mode(type, placement, first_row)
      preparation = mode == :lazy ? nil : prepare(type, placement)
      return nil if preparation && hidden_empty?(placement, preparation)

      laid_widget(type, placement, preparation, mode)
    end

    def show_placement?(type, placement)
      permitted?(type) && visible?(type.visible_if) && visible?(placement.visible_if)
    end

    def hidden_empty?(placement, preparation)
      preparation.state == :empty && placement.empty_state.policy == :hide
    end

    def laid_widget(type, placement, preparation, mode)
      LaidWidget.new(
        id: placement.id, widget: type.id, span: placement.span, component: type.component,
        config: placement.config, preparation: preparation, empty_state: placement.empty_state,
        loading: mode
      )
    end

    def loading_mode(type, placement, first_row)
      placement.loading || type.loading || (first_row ? :eager : :lazy)
    end

    def apply_spans(row, widgets)
      spans = SpanMath.effective(widgets.map(&:span), row.collapse)
      laid = widgets.each_with_index.map { |widget, index| widget.with(span: spans.fetch(index)) }
      LaidRow.new(
        id: row.id, title: row.title, description: row.description, title_size: row.title_size,
        action: row_action(row, laid), buttons: visible_buttons(row), spacing: row.spacing,
        widgets: laid, empty_state: row.empty_state
      )
    end

    def visible_buttons(row)
      row.buttons.select { |button| visible?(button.visible_if) }
    end

    def row_action(row, widgets)
      return nil if row.action.nil?
      return row.action if widgets.any? { |widget| show_action?(widget) }

      nil
    end

    def show_action?(widget)
      return true if widget.loading == :lazy

      widget.preparation&.truncated?
    end

    def prepare(type, placement)
      WidgetPreparer.call(type: type, placement: placement, context: @context)
    rescue StandardError => e
      log_error(placement, e)
      Preparation.error(e)
    end

    def permitted?(type)
      type.permission.nil? || type.permission.call(@context)
    end

    def visible?(predicate)
      return true if predicate.nil?
      return predicate.call(@context) if predicate.respond_to?(:call)

      @context.public_send(predicate)
    end

    def log_error(placement, error)
      return unless defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger

      Rails.logger.error("[RecordingStudioDashboard] widget #{placement.id} #{error.full_message}")
    end
  end
end
