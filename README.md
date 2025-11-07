# Learning Loop Planner

A blockchain-based spaced repetition learning system built on the Stacks blockchain using Clarity smart contracts.

## Overview

Learning Loop Planner transforms reading materials into structured spaced practice tasks, helping users retain knowledge through scientifically-backed spaced repetition techniques. The system captures knowledge from articles and documentation, then intelligently schedules reviews based on adaptive intervals.

## Features

### Knowledge Capture
- Extract question-and-answer pairs from articles and documentation
- Store learning materials on-chain with immutable records
- Track content sources and metadata
- Support for multiple content types and formats

### Spaced Repetition Scheduling
- Adaptive interval calculation based on user performance
- Personalized review scheduling for optimal retention
- Progress tracking and performance analytics
- Difficulty-based interval adjustments

## Architecture

The system consists of two primary smart contracts:

1. **knowledge-capture**: Handles extraction and storage of Q&A pairs from learning materials
2. **spaced-scheduler**: Manages review scheduling using adaptive spaced repetition algorithms

## Smart Contracts

### knowledge-capture.clar
Manages the creation, storage, and retrieval of knowledge items extracted from various sources.

**Key Functions:**
- Create and store Q&A pairs
- Link content to original sources
- Query knowledge items by user or topic
- Update and manage learning content

### spaced-scheduler.clar
Implements spaced repetition scheduling algorithms to optimize learning retention.

**Key Functions:**
- Schedule initial reviews
- Calculate next review intervals based on performance
- Track review completion and accuracy
- Adjust difficulty levels dynamically

## Technology Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Tool**: Clarinet
- **Version Control**: Git

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd Learning-Loop-Planner

# Install dependencies
npm install

# Check contract syntax
clarinet check
```

### Running Tests

```bash
# Run all tests
npm test

# Run specific test file
npm test -- tests/knowledge-capture_test.ts
```

## Usage

### Creating Knowledge Items
Use the `knowledge-capture` contract to store Q&A pairs from your learning materials. Each item is stored on-chain with metadata including source, difficulty, and timestamps.

### Scheduling Reviews
The `spaced-scheduler` contract automatically calculates optimal review intervals based on your performance. As you complete reviews, the system adapts to your learning pace.

## Development

### Project Structure
```
Learning-Loop-Planner/
├── contracts/
│   ├── knowledge-capture.clar
│   └── spaced-scheduler.clar
├── tests/
│   ├── knowledge-capture_test.ts
│   └── spaced-scheduler_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

### Adding New Features
1. Create a new branch from `development`
2. Implement your changes
3. Run `clarinet check` to validate syntax
4. Add tests for new functionality
5. Submit a pull request

## Spaced Repetition Algorithm

The scheduler uses an adaptive algorithm that adjusts intervals based on:
- Review accuracy (correct/incorrect responses)
- Historical performance
- Content difficulty
- Time since last review

**Base intervals:**
- First review: 1 day
- Second review: 3 days
- Third review: 7 days
- Subsequent reviews: exponentially increasing

Intervals are modified by a performance multiplier (0.5x to 2.0x) based on accuracy.

## Security Considerations

- All contracts are non-custodial
- No cross-contract dependencies
- Input validation on all public functions
- Principal-based access control
- Immutable knowledge records

## Roadmap

- [ ] Mobile app integration
- [ ] Social learning features
- [ ] Advanced analytics dashboard
- [ ] Multi-language support
- [ ] Integration with popular reading platforms

## Contributing

Contributions are welcome! Please follow these steps:
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Support

For questions or issues, please open an issue on GitHub.

## Acknowledgments

Built with Clarinet and the Stacks blockchain ecosystem. Inspired by proven spaced repetition systems like Anki and SuperMemo.
