#!/usr/bin/env ruby
# 朝ごはん（月〜金）の型から1週間分を組み立てる。/chef plan のバックエンド。
# 型は config/chef.local.yml の breakfast に持つ。タンパク質と野菜は毎週2種ずつ選び、
# 月〜木に交互で2回ずつ出す。金曜は余り物なので材料は増やさない。
require 'json'
require 'date'
require 'optparse'
require_relative 'config'

module Breakfast
  LABELS = %w[月 火 水 木 金].freeze
  ROTATE_DAYS = 4
  PICKS = 2
  LEFTOVER = '余り物'
  ROTATION_EPOCH = Date.new(2026, 1, 5) # 月曜。ここからの週数で組み合わせを回す

  module_function

  # 週ごとに続きの2種を選ぶ（3種なら AB → CA → BC → AB …）
  def rotate(items, week_start)
    return items if items.size <= PICKS

    offset = (week_start - ROTATION_EPOCH).to_i / 7 * PICKS
    Array.new(PICKS) { |i| items[(offset + i) % items.size] }
  end

  # 名前で選び直す。型に無い名前は、材料が分からないまま買い忘れないよう止める。
  def choose(items, names, week_start)
    return rotate(items, week_start) if names.nil? || names.empty?

    raise ArgumentError, "選べるのは#{PICKS}種まで: #{names.join('、')}" if names.size > PICKS

    names.map do |name|
      items.find { |i| i['name'] == name } ||
        raise(ArgumentError, "「#{name}」は breakfast の型に無いよ（あるのは #{items.map { |i| i['name'] }.join('、')}）")
    end
  end

  # 返り値の days は表示用、ingredients は買い物リスト用（同じ品は週に1回だけ数える）。
  def build(settings, week_start, proteins: nil, vegetables: nil)
    raise ArgumentError, "week_start は月曜にしてね: #{week_start}" unless week_start.monday?

    menus = settings['days']
    unless menus.size == LABELS.size
      raise ArgumentError, "breakfast.days は月〜金の5日分にしてね（今は#{menus.size}日分）"
    end

    picked_p = choose(settings['proteins'], proteins, week_start)
    picked_v = choose(settings['vegetables'], vegetables, week_start)
    raise ArgumentError, 'breakfast.proteins と vegetables に1つ以上書いてね' if picked_p.empty? || picked_v.empty?

    days = menus.each_with_index.map do |menu, i|
      leftover = i >= ROTATE_DAYS
      {
        'date' => (week_start + i).iso8601,
        'label' => LABELS[i],
        'staple' => menu['staple'],
        'protein' => leftover ? LEFTOVER : picked_p[i % picked_p.size]['name'],
        'vegetable' => leftover ? LEFTOVER : picked_v[i % picked_v.size]['name'],
        'fruit' => menu['fruit']
      }
    end
    base = settings['weekly_ingredients']
    ingredients = (base + (picked_p + picked_v).flat_map { |i| i['ingredients'] || [] }).uniq
    { 'days' => days, 'ingredients' => ingredients }
  end
end

def main
  sub = ARGV.shift
  opts = {}
  parser = OptionParser.new
  parser.on('--week-start STR') { |v| opts[:week_start] = v }
  parser.on('--proteins LIST', Array) { |v| opts[:proteins] = v.map(&:strip) }
  parser.on('--vegetables LIST', Array) { |v| opts[:vegetables] = v.map(&:strip) }
  unless sub == 'build'
    warn 'usage: breakfast.rb build --week-start YYYY-MM-DD [--proteins A,B] [--vegetables A,B]'
    exit 1
  end
  parser.parse!(ARGV)
  abort '--week-start が必要だよ' unless opts[:week_start]

  settings = ChefConfig.breakfast_settings
  # 型が未設定なら朝ごはん無しで献立を作れるよう、エラーにせず null を返す
  return puts('null') unless settings

  week = Breakfast.build(settings, Date.parse(opts[:week_start]),
                         proteins: opts[:proteins], vegetables: opts[:vegetables])
  puts JSON.pretty_generate(week)
rescue ArgumentError => e
  abort "ERROR: #{e.message}"
end

main if __FILE__ == $PROGRAM_NAME
