# frozen_string_literal: true

module Demo
  class MetricComponent < ViewComponent::Base
    def self.cache_key(_context, config)
      ["metric", config[:label], config[:value]].join("/")
    end

    def self.prepare(context, config)
      raise "loaded without permission" if context.fail_if_loaded
      return RecordingStudioDashboard::Preparation.empty(message: "dummy.widgets.metric_empty") if config[:value].nil?

      RecordingStudioDashboard::Preparation.content(config)
    end

    def initialize(context:, config:, preparation:)
      @context = context
      @config = config
      @preparation = preparation
    end

    def call
      render FlatPack::Card::Component.new(shadow: :md) do |card|
        card.body do
          tag.div(class: "space-y-2") do
            safe_join([
              render(FlatPack::SectionTitle::Component.new(
                       title: @preparation.data.fetch(:label),
                       size: :md,
                       spacing: :none,
                       level: :h3
                     )),
              tag.p(@preparation.data.fetch(:value).to_s, class: "text-4xl font-bold fp-tabular-nums")
            ])
          end
        end
      end
    end
  end
end
