import { cleanup } from '@testing-library/react'
import { afterEach, beforeEach } from 'vitest'

// Chaque test part d'un navigateur vierge : ni session, ni partie en cours, ni conseil déjà vu.
beforeEach(() => {
    localStorage.clear()
})

afterEach(() => {
    cleanup()
})
