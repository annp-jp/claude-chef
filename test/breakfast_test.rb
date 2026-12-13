require 'minitest/autorun'
require_relative '../scripts/breakfast'

class BreakfastTest < Minitest::Test
  MONDAY = Date.new(2026, 12, 21)

  def food(name, *ingredients)
    { 'name' => name, 'ingredients' => ingredients.map { |i| { 'name' => i } } }
  end

  def settings
    {
      'days' => %w[パン パン ご飯 パン ご飯].map { |s| { 'staple' => s, 'fruit' => s == 'パン' ? 'バナナ' : 'りんご' } },
      'proteins' => [food('ウインナー', 'ウインナー'), food('ベーコン', 'ベーコン'), food('ちくわ', 'ちくわ', 'チーズ')],
      'vegetables' => [food('ブロッコリー', '冷凍ブロッコリー'), food('人参スティック', 'にんじん'), food('サラダ', 'カット野菜')],
      'weekly_ingredients' => [{ 'name' => 'バナナ' }]
    }
  end

  def build(week = MONDAY, **opts)
    Breakfast.build(settings, week, **opts)
  end

  def test_two_kinds_twice_then_leftovers_on_friday
    proteins = build['days'].map { |d| d['protein'] }

    assert_equal 2, proteins.first(4).uniq.size
    assert_equal [2, 2], proteins.first(4).tally.values
    assert_equal '余り物', proteins.last
    assert_equal '余り物', build['days'].last['vegetable']
  end

  def test_dates_staple_and_fruit_follow_the_weekday
    days = build['days']

    assert_equal '2026-12-21', days.first['date']
    assert_equal %w[バナナ バナナ りんご バナナ りんご], days.map { |d| d['fruit'] }
  end

  def test_rotation_changes_weekly_and_covers_everything_in_three_weeks
    weeks = Array.new(3) { |i| build(MONDAY + 7 * i)['days'].first(2).map { |d| d['protein'] }.sort }

    assert_equal 3, weeks.uniq.size
    assert_equal({ 'ウインナー' => 2, 'ベーコン' => 2, 'ちくわ' => 2 }, weeks.flatten.tally)
  end

  def test_chosen_names_override_rotation_and_drive_ingredients
    week = build(proteins: %w[ちくわ ベーコン], vegetables: %w[サラダ])
    names = week['ingredients'].map { |i| i['name'] }

    assert_equal %w[バナナ ちくわ チーズ ベーコン カット野菜], names
  end

  def test_unknown_name_and_non_monday_are_rejected
    assert_raises(ArgumentError) { build(proteins: %w[納豆]) }
    assert_raises(ArgumentError) { build(MONDAY + 1) }
  end
end
