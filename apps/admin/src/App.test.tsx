import { render, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'
import App from './App'

describe('sample dashboard', () => {
  it('labels sample data and shows the daily cap', () => {
    window.history.replaceState({}, '', '/?sample=1')
    render(<App />)
    expect(screen.getByText('Sample data')).toBeTruthy()
    expect(screen.getByText('Today against the daily cap')).toBeTruthy()
    expect(screen.getByText('$6.42')).toBeTruthy()
  })
})
