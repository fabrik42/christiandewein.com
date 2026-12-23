# frozen_string_literal: true

# Org-Mode exports complete HTML documents, including the headline. These hooks
# prepare that markup for the layouts, so the .org files can stay plain.

WORDS_PER_MINUTE = 220

Jekyll::Hooks.register :documents, :post_convert do |doc|
  next unless doc.collection.label == "posts"

  # The layout renders the title itself, next to the date.
  doc.content = doc.content.sub(%r{<h1[^>]*>.*?</h1>\s*}m, "")

  # It leaves an empty intro behind when a post starts with a section.
  doc.content = doc.content.sub(%r{<div class="outline-text-1"[^>]*>\s*</div>\s*}, "")

  # Org wraps includes in a paragraph, but a <figure> is not allowed in there.
  doc.content = doc.content.gsub(%r{<p>\s*(<figure.*?</figure>)\s*</p>}m, '\1')

  # An image at the very top is visible right away, so it should not wait.
  before, figure, after = doc.content.partition(%r{<figure.*?</figure>}m)
  if before.gsub(/<[^>]+>/, "").strip.empty?
    doc.content = before + figure.sub('loading="lazy"', 'fetchpriority="high"') + after
  end

  doc.content.scan(%r{<figure class="article-image">.*?</figure>}m) do |image|
    next if image.match?(/src="[^"]+_w800\./)

    Jekyll.logger.warn "Images:", "#{image[/src="([^"]+)"/, 1]} has no sizes yet, run bin/assets"
  end

  # Do not contact third parties before the reader scrolls to the embed.
  doc.content = doc.content.gsub("<iframe ", '<iframe loading="lazy" ')

  doc.data["sections"] = doc.content.scan(%r{<h2 id="([^"]+)">(.*?)</h2>}m).map do |id, title|
    { "id" => id, "title" => title.gsub(/<[^>]+>/, "").strip }
  end

  words = doc.content.gsub(/<[^>]+>/, " ").split.size
  doc.data["reading_minutes"] = [(words / WORDS_PER_MINUTE.to_f).round, 1].max
end

# Use the generated share card (see bin/assets) unless a page brings its own image.
Jekyll::Hooks.register :site, :post_read do |site|
  (site.pages + site.posts.docs).each do |page|
    slug = page.url.delete_prefix("/").delete_suffix(".html")
    card = "/assets/social/#{slug}.jpg"
    next if slug.empty? || page.data["image"].is_a?(String)
    next unless File.exist?(File.join(site.source, card))

    page.data["image"] = { "path" => card, "width" => 1200, "height" => 630, "alt" => page.data["title"] }
  end
end
