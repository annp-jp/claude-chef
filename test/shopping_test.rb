require 'minitest/autorun'
require_relative '../scripts/shopping'

class ShoppingTest < Minitest::Test
  def cats
    {
      '肉魚' => [{ 'name' => 'ツナ油漬缶', 'amount' => '1缶', 'dishes' => [] }, { 'name' => '豚肉', 'amount' => '', 'dishes' => [] }],
      '野菜' => [{ 'name' => 'たけのこ', 'amount' => '', 'dishes' => [] }, { 'name' => 'にんにくの薄切り', 'amount' => '', 'dishes' => [] }],
      '調味料' => [{ 'name' => '味噌', 'amount' => '', 'dishes' => [] }],
      'その他' => [{ 'name' => '水', 'amount' => '2カップ', 'dishes' => [] }]
    }
  end

  def apply(**opts)
    apply_preferences(cats, pantry_categories: %w[調味料], pantry_items: [], item_notes: {}, **opts)
  end

  def item(result, name)
    result.values.flatten.find { |i| i['name'] == name }
  end

  def test_never_buy_items_are_dropped_and_empty_category_removed
    result = apply

    assert_nil item(result, '水')
    refute result.key?('その他')
  end

  def test_pantry_category_marks_every_item
    assert item(apply, '味噌')['pantry']
    refute item(apply, '豚肉')['pantry']
  end

  def test_pantry_items_match_by_substring
    result = apply(pantry_items: %w[ツナ にんにく])

    assert item(result, 'ツナ油漬缶')['pantry']
    assert item(result, 'にんにくの薄切り')['pantry']
    refute item(result, 'たけのこ')['pantry']
  end

  def test_item_notes_attach_by_substring
    result = apply(item_notes: { 'たけのこ' => '水煮を選ぶ' })

    assert_equal '水煮を選ぶ', item(result, 'たけのこ')['note']
    refute item(result, '豚肉').key?('note')
  end

  def test_original_items_are_not_mutated
    original = cats
    apply_preferences(original, pantry_categories: %w[調味料], pantry_items: [], item_notes: {})

    refute original['調味料'].first.key?('pantry')
  end

  def test_breakfast_ingredients_join_the_same_item_from_dinner
    dinner = [{ 'name' => '焼きうどん', 'ingredients' => [{ 'name' => 'にんじん', 'amount' => '1本', 'category' => '野菜' }] }]
    plan = { 'breakfast' => { 'ingredients' => [{ 'name' => 'にんじん', 'amount' => '2本', 'category' => '野菜' }] } }
    carrot = item(aggregate(dinner + breakfast_recipes(plan)), 'にんじん')

    assert_equal '1本 + 2本', carrot['amount']
    assert_equal %w[焼きうどん 朝ごはん], carrot['dishes']
  end

  def test_blank_amount_is_kept_only_when_mixed_with_a_known_amount
    recipe = ->(amount) { { 'name' => '料理', 'ingredients' => [{ 'name' => 'にんじん', 'amount' => amount, 'category' => '野菜' }] } }

    assert_equal '適量 + 2本', item(aggregate([recipe.(''), recipe.('2本')]), 'にんじん')['amount']
    assert_equal '', item(aggregate([recipe.(''), recipe.('')]), 'にんじん')['amount']
  end

  def test_plan_without_breakfast_adds_nothing
    assert_empty breakfast_recipes({ 'days' => [] })
  end
end
