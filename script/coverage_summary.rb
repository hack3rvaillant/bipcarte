#!/usr/bin/env ruby
# frozen_string_literal: true

# Résumé Markdown de la couverture SimpleCov à partir de coverage/.resultset.json.
# Utilisé localement et dans GitHub Actions (ajouté à $GITHUB_STEP_SUMMARY).
# Usage : ruby script/coverage_summary.rb [chemin/vers/.resultset.json]

require "json"

resultset_path = ARGV[0] || File.expand_path("../coverage/.resultset.json", __dir__)

unless File.exist?(resultset_path)
  warn "Aucun rapport de couverture trouvé : #{resultset_path}"
  exit 1
end

resultset = JSON.parse(File.read(resultset_path))
files = {}

def merge_lines(existing, incoming)
  return incoming.dup if existing.nil?

  existing.each_with_index.map do |value, index|
    other = incoming[index]
    next value if other.nil?
    next other if value.nil?

    value + other
  end
end

def merge_branches(existing, incoming)
  merged = {}
  (existing || []).each { |key, outcomes| merged[key] = outcomes.dup }
  incoming.each do |key, outcomes|
    if merged[key]
      outcomes.each { |outcome, hits| merged[key][outcome] = merged[key][outcome].to_i + hits.to_i }
    else
      merged[key] = outcomes.dup
    end
  end
  merged.map { |key, outcomes| [ key, outcomes ] }
end

resultset.each_value do |payload|
  (payload["coverage"] || {}).each do |file, data|
    entry = files[file] ||= { "lines" => nil, "branches" => [] }
    entry["lines"] = merge_lines(entry["lines"], data["lines"]) if data["lines"]
    entry["branches"] = merge_branches(entry["branches"], data["branches"]) if data["branches"]
  end
end

line_covered = 0
line_total = 0
branch_covered = 0
branch_total = 0

files.each_value do |entry|
  Array(entry["lines"]).each do |hits|
    next if hits.nil?

    line_total += 1
    line_covered += 1 if hits.positive?
  end

  entry["branches"].each do |_key, outcomes|
    outcomes.each_value do |hits|
      branch_total += 1
      branch_covered += 1 if hits.to_i.positive?
    end
  end
end

line_pct = line_total.zero? ? 0.0 : (line_covered * 100.0 / line_total).round(2)
branch_pct = branch_total.zero? ? 0.0 : (branch_covered * 100.0 / branch_total).round(2)

puts "## Couverture SimpleCov"
puts
puts "| Métrique | Couverture | Seuil minimal |"
puts "|---|---|---|"
puts "| Lignes | #{format('%.2f', line_pct)} % (#{line_covered}/#{line_total}) | #{ENV.fetch('COVERAGE_MIN_LINE', '90')} % |"
puts "| Branches | #{format('%.2f', branch_pct)} % (#{branch_covered}/#{branch_total}) | #{ENV.fetch('COVERAGE_MIN_BRANCH', '60')} % |"
puts
puts "Fichiers analysés : #{files.size}"
