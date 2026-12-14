# Case Study: Meridian Freight

## Customer Inbox Modernisation – Client Brief

*Meridian Freight is an invented client, used as the shared example throughout the programme. It is not any group's case.*

### Background

Meridian Freight is a mid-sized logistics company in western India that moves freight by road for business customers: manufacturers, distributors and retailers, between warehouses, hubs and customer sites around Mumbai, Pune, Nashik and Gujarat. It runs its own fleet and works with partner carriers. Each customer works under a master services agreement that sets delivery windows, credits for late delivery, and how damage claims are handled.

Customers contact Meridian mainly by email. A customer service team of agents works from one shared inbox, answering questions about shipments, delivery dates, documents, damage and billing.

The Head of Customer Service has asked for help:

> "Competitors have AI now. Put a GenAI chatbot on our customer inbox."

### Current Business Challenges

- Replies to customer emails are slow, and customers chase the team a second time for the same answer.
- The Head of Customer Service believes most emails are simply customers asking where their shipment is: "Most emails are just people asking where things are."
- To answer a status question, agents check three systems: the transport management system for the shipment, the carrier portal for the latest scan, and the customer record for the account.
- Customers escalate to their account managers when replies are slow. Two large accounts raised slow replies at their last renewal meeting. An account manager: "Two of my largest accounts told me they spend more time chasing us than shipping with us."
- The escalation emails the team has shared all complain about a delivery date that was missed.
- Nobody counts emails by type, so nobody knows what share are about status, claims, documents or billing.
- Damage and loss claims arrive in the same inbox and are handled by the same agents. Agents have sometimes promised compensation that the claims team later refused.
- Some customers ask about late-delivery credits. Only a few senior agents know where the terms sit in each customer's agreement, and amendments can change them.

### What Leadership Expects

- Faster replies to customers, and fewer emails that come back a second time.
- No more escalations to account managers over slow replies, and no renewal put at risk because of them.
- Agents spending their time on the emails that need a person.
- Something visible this quarter: competitors are talking about AI, and the sales team is being asked about it.

### Constraints

- The transport management system will not change this year. IT can provide read access only.
- Customer data, including names, addresses and prices in emails, stays in Meridian's environment in India, and is not transferred out of the region without written consent.
- A person decides every damage or loss claim: the claims team, not customer service agents.
- Nothing may promise a date, a credit or an amount that the systems or the customer's agreement do not support.
- Meridian runs on Microsoft Azure.

### Information the Client Will Share

A sample of recent inbox emails, including the escalation emails; a short note from operations on how agents answer a status question today; a read-only extract of consignment status from the transport management system and the carrier portal; customer agreements and their amendments; the proof-of-delivery and claims handling procedures; and a list of the systems agents use. All data is invented, and it is shared in stages as the programme needs it.

### Where Meridian appears in the programme

The mentor works this case on the slides, so you see each step on a shared example before you take it on your own case.

| Session | What you see on Meridian | Where |
| --- | --- | --- |
| 1 | The request laddered from "a chatbot" to renewals; the request sorted into symptom, problem, solution in disguise and constraint; the first questions, evidence log, problem statement and judgement-log lines | Slides, and the [session 1 example outputs](README.md) |
| 3 | An endpoint that categorises an email, looks up a consignment through a tool, and drafts a reply for an agent to check | Session 3 Azure lab |
| 4 | Answers about late-delivery credits and proof of delivery, grounded in a customer agreement and a procedure, with citations | Session 4 Azure lab |

Later sessions build on it in the same way.
