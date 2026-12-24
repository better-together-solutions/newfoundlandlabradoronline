# frozen_string_literal: true

# Region versions move into CE (Geography::PlaceVersion, shared with settlements). The table is renamed so no rows
# are copied, and it must run before CE's migration, which then finds the table and leaves it alone.
class AdoptRegionVersionsAsPlaceVersions < ActiveRecord::Migration[8.1]
  TABLE = :better_together_geography_place_versions
  REGIONS = :better_together_geography_regions

  def up
    return unless table_exists?(:region_versions) && !table_exists?(TABLE)

    remove_foreign_key :region_versions, REGIONS if foreign_key_exists?(:region_versions, REGIONS)
    remove_index :region_versions, column: %i[region_id valid_from], if_exists: true
    remove_index :region_versions, column: :boundary, if_exists: true
    rename_table :region_versions, TABLE
    rename_column TABLE, :region_id, :place_id
    add_column TABLE, :place_type, :string, null: false, default: 'BetterTogether::Geography::Region'
    change_column_default TABLE, :place_type, from: 'BetterTogether::Geography::Region', to: nil
    add_place_indexes
  end

  def down
    return unless table_exists?(TABLE) && !table_exists?(:region_versions)

    refuse_to_drop_other_places
    remove_index TABLE, name: 'by_geography_place_version_start'
    remove_index TABLE, name: 'by_geography_place_version_boundary'
    remove_column TABLE, :place_type
    rename_column TABLE, :place_id, :region_id
    rename_table TABLE, :region_versions
    restore_region_indexes
  end

  private

  def add_place_indexes
    add_index TABLE, %i[place_type place_id valid_from], unique: true, name: 'by_geography_place_version_start'
    add_index TABLE, :boundary, using: :gist, name: 'by_geography_place_version_boundary'
  end

  def restore_region_indexes
    add_index :region_versions, %i[region_id valid_from], unique: true,
                                                          name: 'index_region_versions_on_region_and_valid_from'
    add_index :region_versions, :boundary, using: :gist
    add_foreign_key :region_versions, REGIONS, column: :region_id
  end

  def refuse_to_drop_other_places
    others = select_value("SELECT COUNT(*) FROM #{TABLE} WHERE place_type <> 'BetterTogether::Geography::Region'")
    raise ActiveRecord::IrreversibleMigration, 'non-region versions exist' if others.to_i.positive?
  end
end
