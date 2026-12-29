---
reference-id: M-20210111-01
layout: wikicrumb 
title: Understanding Automation
first-commit: 2021-01-11
last-updated: 2021-01-11
category: Memo
references:
  - B-20230417-00
---
# Understanding Automation

1. Automation doesn’t happen on the job-level, but the task-level.
2. Automation doesn’t strictly mean human replacement, but more often augmenting a given task.
3. Automation will always need maintenance, updates, and upgrades. There is not a date X, where the process is finished.
4. Automation happens, if it‘s economically beneficial, not if it‘s technically feasible. It‘s — of course — the product and producer of capital.*  **
5. Automation is never seamless, but will always need changes in the environment it has to operate in.
6. The rate of automation and the amount of available jobs in any given economy is not directly correlated.

\* There is an important footnote to this, as for example David Noble [^1] notes: automation is often driven by the availability of a new technology, not a pressing organizational need. Managers tend to automate because they can or because they think others are doing the same and are willing to bend calculations about their economic upside accordingly. At the same time, once implemented, automation is seldom evaluated for its actual impact. Accordingly, many such initiatives do not have the expected impact.

\** A second note: an investment in shiny new technologies can also be seen as a way to market a company or a team to stakeholder/investors. The use of the technology is here primary one of signaling *innovativeness*, less actual use for work.[^2]

---

Keeping this in mind, almost every new technology can be placed in one of the following quadrants.

```mermaid
quadrantChart
    x-axis Management --> Labor
    y-axis Augmentation --> Automation
    quadrant-1 Management & Augmentation
    quadrant-2 Labor & Augmentation
    quadrant-3 Management & Automation
    quadrant-4 Labor & Automation
```

# Tomatoes, Tomatoes

This section from Jack Stilgoe‘s excellent book *How‘s driving innovation?* is in my opinion a perfect example against the technological determinism inherent to the automation discourse. 

Just because technology exists, doesn’t mean it will be adopted. Automation is driven not by technology alone but also by politics and economics.

> If we want to understand the politics of today’s and tomorrow’s technologies, we should look back to the technologies that are now regarded as part of society’s inevitable industrialisation and ask who benefitted and why. The philosopher of technology Langdon Winner asks us to consider the tomato. The tomatoes on a twenty-first century supermarket shelf are the way they are because of a set of organisational and technological choices. 
> The technologisation of the tomato was extraordinarily rapid. In 1960, the tomato fields of California contained fruit in a variety of shapes and sizes and were picked by hand; mostly by the hands of tens of thousands of braceros (immigrant Mexican workers). By 1970, almost all of California’s tomatoes were harvested by machines.[^3]
> 
> The machine that enabled the industrialisation of tomato farming came from a collaboration between a fruit breeder and an aeronautical engineer at the University of California, Davis, in the 1940s. In one pass, the tomato harvester could cut a row of plants, shake the fruit from their stalks and drop them into a trailer. Humans were required only to drive the machine, maintain it, check the tomatoes and throw out any dirt, stalks or small animals that ended up in the trailer. 
> After early attempts to get the fruit to survive the journey from field to trailer intact, the researchers realised that, for the tomato harvester to work as intended, the tomato itself had to be tougher and less tasty—good for ketchup and processed food; bad for salads. Fields had to be rectangular, flat and well-irrigated. Farmers had to learn how to, in the words of one of the engineers, ‘grow for the machine’.[^4] Each device was expensive but, if a farm was big enough to afford one, it could dramatically cut costs.
> 
> […]
> 
> **The tomato machines were available for a number of years before they were deployed widely. They only became popular once policies were introduced to expel cheap immigrant labour. This allowed US farm workers to earn more, but increased farmers’ incentives to automate and turn their fields over to tomatoes.**

[^1]: David F. Noble (1995). Progress without people’. Between the Lines.
[^2]: Matthew Beane (01-03-2020). In Storage, Yet on Display’. Proceedings of 2020 ACM/IEEE International Conference on Human-Robot Interaction (HRI’20). https://doi.org/10.1145/3319502.3374775
[^3]: The economic history of the tomato harvester is explained by Clemens et al.(2018).
[^4]: Quoted in The Tomato Harvester, Boom California, https://boomcalifornia.com/2013/06/24/thinking-through-the-tomato-har vester/