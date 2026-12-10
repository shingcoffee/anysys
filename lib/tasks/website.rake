# frozen_string_literal: true

namespace :website do
  namespace :catalog do
    desc "Insert any new platform website layouts and skeletons from code seeds"
    task sync: :environment do
      Websites::Catalog.sync!
      puts "Website catalog synced: #{WebsiteLayout.count} layouts, #{WebsiteSkeleton.count} skeletons"
    end

    desc "Overwrite platform website layouts and skeletons with their code seeds"
    task refresh: :environment do
      Websites::Catalog.refresh!
      puts "Website catalog refreshed: #{WebsiteLayout.count} layouts, #{WebsiteSkeleton.count} skeletons"
    end
  end

  namespace :pages do
    desc "Fill blank or retired stock media on existing website pages (CUSTOMER_ID=... for one tenant)"
    task fill_media: :environment do
      customer_ids = ENV["CUSTOMER_ID"].present? ? [ENV["CUSTOMER_ID"].to_i] : WebsitePage.distinct.pluck(:customer_id)
      customer_ids.each do |customer_id|
        result = Websites::Activities::FillPageMedia.call(customer_id: customer_id)
        puts "Customer #{customer_id}: #{result.updated_ids.size} pages updated"
      end
    end
  end
end
