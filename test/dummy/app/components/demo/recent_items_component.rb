# frozen_string_literal: true

module Demo
  class RecentItemsComponent < ViewComponent::Base
    ITEMS = [
      { title: "Spring release", detail: "Updated yesterday" },
      { title: "Tour photos", detail: "Updated 2 days ago" },
      { title: "Press quotes", detail: "Updated last week" },
      { title: "Radio session", detail: "Updated this morning" }
    ].freeze

    def self.cache_key(_context, config)
      ["recent", config[:limit], config[:display], config[:source]].join("/")
    end

    def self.prepare(_context, config)
      if config[:source].to_s == "empty"
        return RecordingStudioDashboard::Preparation.empty(message: "dummy.widgets.recent_items_empty")
      end

      limit = Integer(config.fetch(:limit, 3))
      display = config.fetch(:display, :grid).to_sym
      RecordingStudioDashboard::Preparation.content(
        { items: ITEMS.first(limit), display: display },
        truncated: ITEMS.size > limit
      )
    end

    def initialize(context:, config:, preparation:)
      @context = context
      @config = config
      @preparation = preparation
    end

    def call
      return render(carousel) if @preparation.data.fetch(:display) == :carousel

      render(FlatPack::Grid::Component.new(cols: 3, gap: :md)) do
        safe_join(items.map { |item| card(item) })
      end
    end

    private

    def card(item)
      render FlatPack::Card::Component.new do |card|
        card.body do
          tag.div(class: "space-y-2") do
            safe_join([
              render(FlatPack::SectionTitle::Component.new(
                       title: item.fetch(:title),
                       size: :md,
                       spacing: :none,
                       level: :h3
                     )),
              tag.p(item.fetch(:detail), class: "text-sm leading-6", data: { collection_item: item.fetch(:title) })
            ])
          end
        end
      end
    end

    def carousel
      FlatPack::Carousel::Component.new(
        slides: items.map { |item| { type: :html, html: slide_html(item) } },
        items_per_view_desktop: 2,
        items_per_view_tablet: 1,
        aspect_ratio: "16/9",
        aria_label: "Recent items"
      )
    end

    def slide_html(item)
      render(FlatPack::SectionTitle::Component.new(
               title: item.fetch(:title),
               size: :md,
               spacing: :none,
               level: :h3
             )) + tag.p(item.fetch(:detail))
    end

    def items
      @preparation.data.fetch(:items)
    end
  end
end
