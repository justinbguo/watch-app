import { describe, expect, it } from 'vitest'
import { compactUsd, integer, parseConfigInput } from './format'

describe('format', () => {
  it('keeps sub-cent AI costs readable', () => {
    expect(compactUsd(0.0042)).toBe('$0.0042')
    expect(compactUsd(10)).toBe('$10.00')
  })

  it('formats counts with grouping', () => {
    expect(integer(4900)).toBe('4,900')
  })

  it('parses settings inputs without inventing types', () => {
    expect(parseConfigInput('3')).toBe(3)
    expect(parseConfigInput('false')).toBe(false)
    expect(parseConfigInput('{"free":5,"paid":50}')).toEqual({ free: 5, paid: 50 })
  })
})
